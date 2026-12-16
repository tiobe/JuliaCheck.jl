module GlobalVariableHelpers

using JuliaSyntax: SyntaxNode, kind, children, numchildren, @K_str, @KSet_str
using ..Properties: get_func_name, haschildren, is_anonymous_function, is_assignment,
    is_function, is_macro, is_module
using ..SyntaxNodeHelpers: ancestors

export created_globals
export global_assignees
export is_inside_function
export module_level_names

"""
Whether `node` is in the body of a function: a named function, an anonymous one (`x -> x`),
a `do` block or a macro. A `global` statement there is run when the function is called, not
when the module is loaded.
"""
function is_inside_function(node::SyntaxNode)::Bool
    return any(ancestors(node)) do ancestor
        is_function(ancestor) || is_macro(ancestor) || kind(ancestor) in KSet"-> do"
    end
end

"""
The identifiers that get a value from the left-hand side of an assignment: `a` in `a = 1`
and `a::Int = 1`, and each name in `a, b = 1, 2`, `(a, b::Int) = 1, 2` and
`a, rest... = 1, 2, 3`.

A field or an element, as in `a.b = 1` and `a[1] = 1`, changes what a variable holds, and no
variable gets a value, so it has no identifiers. Neither has a name that is computed.
"""
function _assigned_identifiers(lhs::SyntaxNode)::Vector{SyntaxNode}
    if kind(lhs) == K"Identifier"
        return [lhs]
    elseif kind(lhs) in KSet":: ..." && haschildren(lhs)
        return _assigned_identifiers(first(children(lhs)))
    elseif kind(lhs) == K"tuple"
        return reduce(vcat, map(_assigned_identifiers, children(lhs)); init=SyntaxNode[])
    end
    return SyntaxNode[]
end

"""
The identifiers that a `global` statement gives a value to with a plain `=`: `X` in
`global X = 1`, and `A` and `B` in `global A, B = 1, 2`. They are in source order.

Not included: a name that is only declared, `global X`, or changed by an operator,
`global X += 1`; a field or an element, `global X.y = 1`; and a constant,
`global const X = 1` and `const global X = 1`.
"""
function global_assignees(statement::SyntaxNode)::Vector{SyntaxNode}
    if kind(statement) != K"global" || kind(statement.parent) == K"const"
        return SyntaxNode[]
    end
    assignees = SyntaxNode[]
    for assignment in filter(is_assignment, children(statement))
        lhs = first(children(assignment))
        append!(assignees, _assigned_identifiers(lhs))
    end
    return assignees
end

"""
The identifiers that a `global` statement in a function creates: the ones that
`global_assignees` gives, when the module has no global variable of that name at its level,
see `module_level_names`. The statement creates them, as the name was not there before
it ran. That is `global X = 1` in `function f() ... end` when nothing at the level of the
module is called `X`.

Nothing is created by a statement that is not in a function, as it is at the module level
already, or by one that only changes a variable that the module has.

A name can be given a value by code that is not in the file, like another file that the
module includes, and then this says that a statement creates a variable that it only
changes. The file is all that is known.
"""
function created_globals(statement::SyntaxNode)::Vector{SyntaxNode}
    assignees = global_assignees(statement)
    if isempty(assignees) || !is_inside_function(statement)
        return SyntaxNode[]
    end
    bound = module_level_names(_enclosing_module(statement))
    return filter(name -> !(string(name) in bound), assignees)
end

"The module that `node` is in, or the root of the file if there is none."
function _enclosing_module(node::SyntaxNode)::SyntaxNode
    enclosing = ancestors(node)
    index = findfirst(is_module, enclosing)
    return isnothing(index) ? last(enclosing) : enclosing[index]
end

"""
The names that the code at the level of a module may bind, given the module node, or the
root of a file. It includes what is defined by a function, a macro, a struct, an abstract or
primitive type, a module, an import or a `using`, what is assigned or declared with a type,
and what a `global` statement names, wherever it is, except in the body of a function.

It is on purpose a larger set than the variables that exist when the module is loaded, as
it is used to tell that a name is new:
- Where the assignment is does not matter, so the variable of a `for` loop and the
  assignments in its body are in the set although they are local.
- A macro call may define any name that it is given, as `@enum Color red green` defines
  `red`, so each identifier in a macro call is in the set.
- The fields of a struct are not in the set, and neither is anything in the body of a
  function.
"""
function module_level_names(scope::SyntaxNode)::Set{String}
    names = Set{String}()
    body = is_module(scope) ? last(children(scope)) : scope
    for statement in something(children(body), SyntaxNode[])
        _collect_names!(names, statement, false)
    end
    return names
end

"The kinds of node that define a name, and have a body that is not at the module level."
const DEFINITION_KINDS = KSet"struct abstract primitive"

"""
Add to `names` what `node` binds. In `everything` mode, which is for the arguments of a
macro call, every identifier is added.
"""
function _collect_names!(names::Set{String}, node::SyntaxNode, everything::Bool)::Nothing
    node_kind = kind(node)
    if node_kind == K"Identifier"
        everything && push!(names, string(node))
    elseif is_function(node) || is_macro(node)
        _add_function_name!(names, node)
    elseif node_kind in KSet"-> do"
        # The body of an anonymous function, which is not at the level of the module.
    elseif node_kind in DEFINITION_KINDS || is_module(node)
        _add_definition_name!(names, node)
    elseif node_kind in KSet"import using"
        _collect_identifiers!(names, node)
    elseif node_kind == K"macrocall"
        foreach(argument -> _collect_names!(names, argument, true), children(node))
    else
        _add_binding_names!(names, node)
        for child in something(children(node), SyntaxNode[])
            _collect_names!(names, child, everything)
        end
    end
    return nothing
end

"""
Add the names that `node` itself binds, and not the ones in its operands: those of an
assignment, a declaration with a type, and a `global` statement that gives no value.
"""
function _add_binding_names!(names::Set{String}, node::SyntaxNode)::Nothing
    if kind(node) == K"global"
        bare = filter(child -> kind(child) == K"Identifier", children(node))
        union!(names, string.(bare))
    elseif is_assignment(node)
        lhs = first(children(node))
        union!(names, string.(_assigned_identifiers(lhs)))
    elseif kind(node) == K"::" && _is_statement(node)
        union!(names, string.(_assigned_identifiers(node)))
    end
    return nothing
end

"Whether `node` is a statement of a block, or the declaration of a variable."
function _is_statement(node::SyntaxNode)::Bool
    return !isnothing(node.parent) && kind(node.parent) in KSet"block toplevel global const"
end

"Add the name of a function or a macro, when it is not an anonymous function."
function _add_function_name!(names::Set{String}, node::SyntaxNode)::Nothing
    if !is_anonymous_function(node)
        name = get_func_name(node)
        if !isnothing(name) && kind(name) == K"Identifier"
            push!(names, string(name))
        end
    end
    return nothing
end

"Add the name of a struct, an abstract or primitive type, or a module."
function _add_definition_name!(names::Set{String}, node::SyntaxNode)::Nothing
    if numchildren(node) > 0
        head = first(children(node))
        while kind(head) in KSet"<: curly" && haschildren(head)
            head = first(children(head))
        end

        if kind(head) == K"Identifier"
            push!(names, string(head))
        end
    end
    return nothing
end

"Add every identifier in `node`."
function _collect_identifiers!(names::Set{String}, node::SyntaxNode)::Nothing
    if kind(node) == K"Identifier"
        push!(names, string(node))
    end

    for child in something(children(node), SyntaxNode[])
        _collect_identifiers!(names, child)
    end
    return nothing
end

end # module GlobalVariableHelpers
