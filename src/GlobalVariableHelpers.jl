module GlobalVariableHelpers

using JuliaSyntax: SyntaxNode, kind, children, numchildren, @K_str, @KSet_str
using ..Properties: NullableNode, get_func_name, haschildren, is_anonymous_function,
    is_assignment, is_broadcasting, is_dot_macro_call, is_function, is_macro, is_module,
    is_quoted_code
using ..SyntaxNodeHelpers: ancestors

export assigned_identifiers
export constant_assignments
export created_globals
export declared_globals
export global_assignees
export holds_non_module_code
export is_global_constant
export is_inside_function
export module_level_names
export unneeded_globals

"""
Whether `node` is in the body of a function: a named function, an anonymous one (`x -> x`),
a `do` block or a macro. A `global` statement there is run when the function is called, not
when the module is loaded.
"""
function is_inside_function(node::SyntaxNode)::Bool
    return any(_is_function_like, ancestors(node))
end

"""
Whether `node` is a `const` statement that defines a constant of a module, or of the file
outside any module. A `const` in a function is a syntax error in Julia, and one in a struct
is the field of a struct, which is not a constant of the program. Nor is one in quoted code,
`quote` and `@eval`, which does not run where it is written.
"""
function is_global_constant(node::SyntaxNode)::Bool
    return kind(node) == K"const" && !any(holds_non_module_code, ancestors(node))
end

"""
Whether `node` is a construct that holds code that is not at the level of a module: a
function of any form, a struct, and quoted code. A node is at the level of a module when
none of its ancestors is one of those.
"""
function holds_non_module_code(node::SyntaxNode)::Bool
    return _is_function_like(node) || kind(node) == K"struct" || is_quoted_code(node)
end

"""
The assignments of the `const` node `node`, in source order: `A = 1` in `const A = 1`,
`const global A = 1` and `global const A = 1`. It is empty for a node that is not a `const`,
and for a `const` without a value, like the field `const bits::Vector{UInt64}` of a struct.
"""
function constant_assignments(node::SyntaxNode)::Vector{SyntaxNode}
    assignments = SyntaxNode[]
    if kind(node) == K"const" && haschildren(node)
        for child in children(node)
            _add_constant_assignments!(assignments, child)
        end
    end
    return assignments
end

"Add the assignment in `node`, which is it, or the `global` that has it."
function _add_constant_assignments!(
        assignments::Vector{SyntaxNode}, node::SyntaxNode
    )::Nothing
    if kind(node) == K"=" && haschildren(node)
        push!(assignments, node)
    elseif kind(node) == K"global" && haschildren(node)
        for child in children(node)
            _add_constant_assignments!(assignments, child)
        end
    end
    return nothing
end

"Whether `node` is a function of any form, or a macro."
function _is_function_like(node::SyntaxNode)::Bool
    return is_function(node) || is_macro(node) || kind(node) in KSet"-> do"
end

"""
The function that `node` is in, when it is in another function too, the outermost one. A
`global` declaration is judged by the whole of it, as a function nested in it may change
the variable, and a variable that the outer function has can hide the global one.
"""
function _outermost_function(node::SyntaxNode)::NullableNode
    functions = filter(_is_function_like, ancestors(node))
    return isempty(functions) ? nothing : last(functions)
end

"""
The identifiers that get a value from the left-hand side of an assignment: `a` in `a = 1`
and `a::Int = 1`, and each name in `a, b = 1, 2`, `(a, b::Int) = 1, 2` and
`a, rest... = 1, 2, 3`.

A field or an element, as in `a.b = 1` and `a[1] = 1`, changes what a variable holds, and no
variable gets a value, so it has no identifiers. Neither has a name that is computed.
"""
function assigned_identifiers(lhs::SyntaxNode)::Vector{SyntaxNode}
    if kind(lhs) == K"Identifier"
        return [lhs]
    elseif kind(lhs) in KSet":: ..." && haschildren(lhs)
        return assigned_identifiers(first(children(lhs)))
    elseif kind(lhs) == K"tuple"
        return reduce(vcat, map(assigned_identifiers, children(lhs)); init=SyntaxNode[])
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
    return _global_names(statement, false)
end

"""
The identifiers that a `global` statement names, in source order: the ones that it gives a
value to, which `global_assignees` returns, and the ones that it only declares, as in
`global A, B`.

Not included are the same as there: a name that an operator changes, a field or an
element, and a constant.
"""
function declared_globals(statement::SyntaxNode)::Vector{SyntaxNode}
    return _global_names(statement, true)
end

"The identifiers of a `global` statement that get a value, and the declared ones if `bare`."
function _global_names(statement::SyntaxNode, bare::Bool)::Vector{SyntaxNode}
    if kind(statement) != K"global" || _is_constant_declaration(statement)
        return SyntaxNode[]
    end
    return SyntaxNode[
        name for child in children(statement) for name in _names_of_child(child, bare)
    ]
end

"The identifiers of `child`, in a `global`, that get a value, and declared ones if `bare`."
function _names_of_child(child::SyntaxNode, bare::Bool)::Vector{SyntaxNode}
    if bare && kind(child) == K"Identifier"
        return [child]
    elseif is_assignment(child)
        return assigned_identifiers(first(children(child)))
    end
    return SyntaxNode[]
end

"Whether `statement` is the `global` of a constant, as in `const global X = 1`."
function _is_constant_declaration(statement::SyntaxNode)::Bool
    return !isnothing(statement.parent) && kind(statement.parent) == K"const"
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

"""
The identifiers that a `global` statement in a function declares, and that the function does
not need to declare: the module has a variable of that name at its level, see
`module_level_names`, and nothing in the function gives the name a value. Reading a global
variable and changing what it holds, `X[1] = 2`, `X.field = 2`, `X .= 2` and `push!(X, 2)`,
do not need the statement, which is needed to assign the variable.

The whole of the function is searched, with the functions that are in it, and as little as
a possible assignment is enough for a name to stay out, see `_rebound_names`. Code in a
template, `quote` and `@eval`, is not searched: it does not run where it is written, and
what it assigns, it does without the statement. A name that the module does not have is left
out, as the declaration may be what makes the variable, or the module may get it in a file
that is not known.

Nothing is returned for a statement that is not in a function, as `global` has no use there,
and for a name that is given a value in the statement itself, `global X = 1`.
"""
function unneeded_globals(statement::SyntaxNode)::Vector{SyntaxNode}
    function_node = _outermost_function(statement)
    declared = _only_declared(statement)
    if isnothing(function_node) || isempty(declared)
        return SyntaxNode[]
    end
    known = module_level_names(_enclosing_module(statement))
    rebound = _rebound_names(function_node)
    return filter(name -> string(name) in known && !(string(name) in rebound), declared)
end

"The identifiers of a `global` statement that it declares and gives no value."
function _only_declared(statement::SyntaxNode)::Vector{SyntaxNode}
    if kind(statement) != K"global" || _is_constant_declaration(statement)
        return SyntaxNode[]
    end
    return filter(_is_identifier, children(statement))
end

"""
The names that the code of `node` may give a value to, so that a `global` declaration of the
name may be needed. It is on purpose a larger set than the variables that are assigned:
- The assignments of a macro call are added with the name at the start of what is assigned,
  `X` for `X.field = 1`, as a macro may assign the variable, like `@reset X.field = 1` does.
- The variable of a `for` loop and a `catch`, a name that a function, a struct or `local`
  defines, are in the set, although they are not always the global variable.
Not in the set are the assignments to a field or an element, `X[1] = 2`, and the ones that
update what is held, `X .= 2`, `X .+= 2` and `@. X = 2`, as the variable is the same after
them. Nor are the assignments in a template, `quote X = 1 end`, `:(X = 1)` and
`@eval X = 1`: they are not run in the function, and `@eval` assigns the variable of the
module without the statement.
What is interpolated in a template with `\$` is run in the function, and is in the set.
"""
function _rebound_names(node::SyntaxNode)::Set{String}
    names = Set{String}()
    _collect_rebound!(names, node, false)
    return names
end

"""
Whether `node` calls a macro that may give a value to the names that it is given, and not
the macro `@.`, which only writes the dots of a broadcast.
"""
function _is_macro_that_may_assign(node::SyntaxNode)::Bool
    return kind(node) == K"macrocall" && !is_dot_macro_call(node)
end

"Add the names that `node` and what is in it may give a value to."
function _collect_rebound!(names::Set{String}, node::SyntaxNode, in_macro::Bool)::Nothing
    in_macro = in_macro || _is_macro_that_may_assign(node)
    if is_quoted_code(node)
        _collect_template!(names, node, in_macro)
        return nothing
    end

    _add_rebound_names!(names, node, in_macro)
    for child in something(children(node), SyntaxNode[])
        _collect_rebound!(names, child, in_macro)
    end
    return nothing
end

"""
Add the names that the parts of a template that are run in the function may give a value to.
They are the ones that are interpolated with `\$`, as in `quote \$(X = 1) end`.
"""
function _collect_template!(names::Set{String}, node::SyntaxNode, in_macro::Bool)::Nothing
    if kind(node) == K"$"
        _collect_rebound!(names, node, in_macro)
        return nothing
    end

    for child in something(children(node), SyntaxNode[])
        _collect_template!(names, child, in_macro)
    end
    return nothing
end

"Add the names that `node` itself may give a value to, and not the ones in its operands."
function _add_rebound_names!(names::Set{String}, node::SyntaxNode, in_macro::Bool)::Nothing
    node_kind = kind(node)
    if node_kind in KSet"= op=" && haschildren(node)
        _add_assigned_names!(names, node, in_macro)
    elseif node_kind == K"in" && _is_loop_variable(node)
        variable = first(children(node))
        _add_names!(names, assigned_identifiers(variable))
    elseif node_kind == K"catch" && haschildren(node)
        variable = first(children(node))
        _add_names!(names, filter(_is_identifier, [variable]))
    elseif node_kind in KSet"local outer"
        _add_names!(names, filter(_is_identifier, children(node)))
    elseif node_kind == K"::" && _is_statement(node)
        _add_names!(names, assigned_identifiers(node))
    elseif is_function(node) || is_macro(node)
        _add_function_name!(names, node)
    elseif node_kind in DEFINITION_KINDS
        _add_definition_name!(names, node)
    end
    return nothing
end

"""
Add what an assignment, `=` or an operator like `+=`, gives a value to: the names of its
left-hand side. A broadcast, `X .= 1` and `@. X = 1`, gives none. In a macro call, the name
at the start of the left-hand side is added too, but for `@.`, which is known to broadcast.
"""
function _add_assigned_names!(names::Set{String}, node::SyntaxNode, in_macro::Bool)::Nothing
    lhs = first(children(node))
    if !is_broadcasting(node) && (kind(node) == K"op=" || is_assignment(node))
        _add_names!(names, assigned_identifiers(lhs))
    end

    if in_macro
        while kind(lhs) in KSet". ref" && haschildren(lhs)
            lhs = first(children(lhs))
        end
        kind(lhs) == K"Identifier" && push!(names, string(lhs))
    end
    return nothing
end

"Add the names of `nodes`, which are identifiers."
function _add_names!(names::Set{String}, nodes::Vector{SyntaxNode})::Nothing
    union!(names, string.(nodes))
    return nothing
end

"Whether `node` is an identifier."
_is_identifier(node::SyntaxNode)::Bool = kind(node) == K"Identifier"

"Whether `node` is the `i in range` of a `for` loop or a generator."
function _is_loop_variable(node::SyntaxNode)::Bool
    return haschildren(node) && !isnothing(node.parent) && kind(node.parent) == K"iteration"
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
  `red`, so each identifier in a macro call is in the set. The macro `@.` is the exception:
  it only adds the dots of a broadcast, so its code is read as if the dots were written.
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
    elseif _is_macro_that_may_assign(node)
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
        union!(names, string.(assigned_identifiers(lhs)))
    elseif kind(node) == K"::" && _is_statement(node)
        union!(names, string.(assigned_identifiers(node)))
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
