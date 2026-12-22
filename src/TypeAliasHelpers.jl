module TypeAliasHelpers

using ..GlobalVariableHelpers: constant_assignments, holds_non_module_code
using JuliaSyntax: SyntaxNode, children, kind, numchildren, @K_str, @KSet_str
using ..Properties: haschildren, is_assignment, is_constant, is_union_decl
using ..SyntaxNodeHelpers: ancestors, extract_special_value, is_in_global_scope

export alias_name
export BASE_TYPE_NAMES
export is_known_type
export is_plain_alias
export is_type_alias
export is_type_variable
export known_type_names
export union_value
export uses_known_type

"A node, or nothing."
const NullableNode = Union{SyntaxNode, Nothing}

"""
The names of the types of `Core` and `Base` that are known to be types when they stand on
their own: as the element type of an array, `Function[sin, cos]`, and as the value of an
alias, `const Index = Int`. A name can be a variable as well, even when it is written like a
type, as `Workqueues[i]` is in Julia's own `task.jl`, and the code does not tell the two
apart. So only this list is known. A type that the program defines is known only when the
file declares it, see `known_type_names`.
"""
const BASE_TYPE_NAMES = (
    # Numbers
    "Number", "Real", "Integer", "Signed", "Unsigned", "AbstractFloat", "Bool", "Int",
    "Int8", "Int16", "Int32", "Int64", "Int128", "UInt", "UInt8", "UInt16", "UInt32",
    "UInt64", "UInt128", "Float16", "Float32", "Float64", "BigInt", "BigFloat", "Rational",
    "Complex", "ComplexF16", "ComplexF32", "ComplexF64",
    # The types of C
    "Cchar", "Cuchar", "Cshort", "Cushort", "Cint", "Cuint", "Clong", "Culong", "Clonglong",
    "Culonglong", "Cfloat", "Cdouble", "Csize_t", "Cssize_t",
    # Text
    "Char", "String", "Symbol", "AbstractChar", "AbstractString", "SubString", "Regex",
    # Other types that are used as the type of an element
    "Any", "Nothing", "Missing", "Function", "Type", "DataType", "Module", "Expr", "Tuple",
    "NamedTuple", "Pair", "Vector", "Matrix", "Array", "AbstractArray", "AbstractVector",
    "Dict", "AbstractDict", "Set", "AbstractSet", "UnitRange", "StepRange", "Cmd", "IO",
    "Task", "Exception", "VersionNumber",
)

"""
Whether `node` is the assignment of a type alias: a constant whose value is a type, like
`const Scores = Vector{Int}`, `const Optional = Union{T, Nothing} where T` and
`const Index = Int`. A type is not a variable that holds a value, so a rule about variables
does not apply to it, and the same goes for the rules about the constants that are values.

The value is a type when it is
- a parameterized type, `Stack{Scope}`, with or without `where` clauses;
- the name of a type that is known, see `BASE_TYPE_NAMES`, qualified with `Base` or `Core`
  or not, or one of the `known` names, see `known_type_names`.

The constant can have a type annotation, `const Alias::Type = Vector{Int}`, and its name can
have parameters, `const Optional{T} = Union{T, Nothing}`. `global const` and `const global`
count as well. A tuple of names, as in `const A, B = Vector{Int}, Set{Int}`, is not an
alias: it is not known which value goes with which name. And a value that is not known to
be a type, like `const Alias = other_name`, or a call, like `const Alias = typeof(1)`, does
not count: the syntax does not say what they are.

`node` is that of the assignment, `=`, and not that of the `const`.
"""
function is_type_alias(node::SyntaxNode, known::Set{String})::Bool
    if !_is_constant_assignment(node)
        return false
    end
    target, value = children(node)
    return !isnothing(_alias_name(target)) && is_known_type(value, known)
end

"As `is_type_alias(node, known)`, with the names that are known in the file of `node`."
function is_type_alias(node::SyntaxNode)::Bool
    return is_type_alias(node, known_type_names(_root(node)))
end

"""
Whether `node` is the assignment of a plain alias: a constant that is another name for what
the value names, like `const Artifacts = PkgArtifacts`, `const getproperty = getfield` and
`const PackageSpec = Pkg.Types.PackageSpec`. The value is a name, qualified or not, and the
code does not say what it names: a type, a module, a function or a value. So a rule about
how the name of a value is written does not apply to it.

A value like `nothing`, `missing`, `Inf` or `NaN` is not the name of something else, and a
constant with a type annotation or with parameters is not a plain alias.

`node` is that of the assignment, `=`.
"""
function is_plain_alias(node::SyntaxNode)::Bool
    if !_is_constant_assignment(node)
        return false
    end
    target, value = children(node)
    return kind(target) == K"Identifier" && _is_name(value) &&
        isnothing(extract_special_value(value))
end

"Whether `node` is a name, `a`, or a qualified name, `A.b` and `A.B.c`."
function _is_name(node::SyntaxNode)::Bool
    if kind(node) == K"."
        return numchildren(node) == 2 && _is_name(first(children(node)))
    end
    return kind(node) == K"Identifier"
end

"""
Whether `node` is the assignment of a variable that holds a type, and is not a constant:
`Alias = Vector{Int}` and `MyUnion = Union{Float64, Nothing}`, at the level of a module or
of the file. The same values make `is_type_alias` true when the assignment is a `const`.

The variable can have a type annotation, `Alias::DataType = Int`, and the keyword `global`,
`global Alias = Int`. Not counted:
- an assignment in a function, a loop, a `let`, a `try` or a macro call, as the variable is
  not one of the module there, or it is not known to be. A `const` is not possible in a
  function: `const` on a local variable is a syntax error;
- `Alias{T} = Union{T, Nothing}`: the name with parameters is a constant, whatever the
  keyword `const` says;
- a tuple of names, `A, B = Int, Float64`, and a chained assignment, `A = B = Int`: it is
  not known which value goes with which name;
- a value that is not known to be a type, see `is_type_alias`.

`node` is that of the assignment, `=`.
"""
function is_type_variable(node::SyntaxNode, known::Set{String})::Bool
    if !is_assignment(node) || numchildren(node) != 2
        return false
    end
    target, value = children(node)
    if isnothing(_alias_name(target)) || _has_parameters(target)
        return false
    end
    statement = node
    while !isnothing(statement.parent) && kind(statement.parent) in KSet"global const"
        if kind(statement.parent) == K"const"
            return false
        end
        statement = statement.parent
    end
    return is_in_global_scope(statement) && is_known_type(value, known)
end

"As `is_type_variable(node, known)`, with the names that are known in the file of `node`."
function is_type_variable(node::SyntaxNode)::Bool
    return is_type_variable(node, known_type_names(_root(node)))
end

"""
The `Union{...}` that is the value of the assignment `node`, also with `where` clauses,
as in `Optional = Union{T, Nothing} where T`, or nothing if its value is not a union.
"""
function union_value(node::SyntaxNode)::NullableNode
    if !is_assignment(node) || numchildren(node) != 2
        return nothing
    end
    value = last(children(node))
    # Each `where` clause wraps the union in a node of its own: `(where (where U T) S)`.
    while kind(value) == K"where" && haschildren(value)
        value = first(children(value))
    end
    return is_union_decl(value) ? value : nothing
end

"Whether the target of an assignment has type parameters, `A{T}` and `A{T}::Type`."
function _has_parameters(target::SyntaxNode)::Bool
    if kind(target) == K"::" && haschildren(target)
        return _has_parameters(first(children(target)))
    end
    return kind(target) == K"curly"
end

"""
The names that are known to be types in the file of `root`, besides those of
`BASE_TYPE_NAMES`: the ones of the structs, abstract types and primitive types that it
declares, and of the type aliases that it defines, with the name of a type that is known as
the value. The module that declares a name is not looked at, as the code does not say which
module a name is read in.

The names of the aliases that are defined in other files are not known. Neither are those of
a type that is made by a macro, like `@enum`.
"""
function known_type_names(root::SyntaxNode)::Set{String}
    collected = Collected(Set{String}(), Tuple{String, SyntaxNode}[])
    _collect!(collected, root, true)
    known = collected.declared
    definitions = collected.definitions
    # An alias can be that of another alias, `const B = A`, so a name that is added can
    # make another one known: repeat until no name is left to add.
    added = true
    while added
        added = false
        for (name, value) in definitions
            if !(name in known) && is_known_type(value, known)
                push!(known, name)
                added = true
            end
        end
    end
    return known
end

"""
What the walk of a file collects, see `_collect!`: the names of the types that it declares,
wherever they are, and the name and the value of each constant that is at the level of a
module.
"""
struct Collected
    declared::Set{String}
    definitions::Vector{Tuple{String, SyntaxNode}}
end

"""
Walk the tree of `node` once, and collect what `known_type_names` needs in `collected`.
`at_module_level` is whether `node` is at the level of a module, see
`holds_non_module_code`.
"""
function _collect!(collected::Collected, node::SyntaxNode, at_module_level::Bool)::Nothing
    if _is_type_declaration(node)
        name = _declared_name(node)
        if !isnothing(name)
            push!(collected.declared, string(name))
        end
    elseif at_module_level && is_constant(node)
        _add_definitions!(collected.definitions, node)
    end

    if haschildren(node)
        inner_level = at_module_level && !holds_non_module_code(node)
        for child in children(node)
            _collect!(collected, child, inner_level)
        end
    end
    return nothing
end

"""
Whether the value of the assignment `node` has a name that is one of the `known` names: a
type that the file declares, or an alias that it defines, as `Point` in
`const Points = Vector{Point}`. The value cannot be given before that type, so code that
moves the assignment up, above the declaration, does not work. The names of `Base` are not
in `known`, and the assignment can be above anything when only those are used.

The name is looked up in the whole file: where the declaration is, and in which module, is
not looked at. So an alias that is written before the type that it names, which does not
load, and one that uses an imported type whose name another module of the file declares, are
both counted as using a known type. That keeps the check quiet when it is not sure, as a
declaration can be inside a macro call or a block.
"""
function uses_known_type(node::SyntaxNode, known::Set{String})::Bool
    if !is_assignment(node) || numchildren(node) != 2
        return false
    end
    return _uses_name(last(children(node)), known)
end

"Whether `node`, or a node in it, is an identifier that is one of the `known` names."
function _uses_name(node::SyntaxNode, known::Set{String})::Bool
    if kind(node) == K"Identifier"
        return string(node) in known
    end
    return haschildren(node) && any(child -> _uses_name(child, known), children(node))
end

"""
The identifier that is the name which the declaration `node` of a struct, an abstract type
or a primitive type gives, or nothing if the head of the declaration is not a plain name:
`Foo` in `struct Foo`, `struct Foo{T}` and `struct Foo <: Bar`, and nothing in
`struct \$name` and `struct \$(esc(name))`, which quoted code has: they do not say what the
name is.
"""
function _declared_name(node::SyntaxNode)::NullableNode
    if !haschildren(node)
        return nothing
    end
    head = first(children(node))
    while kind(head) in KSet"<: curly" && haschildren(head)
        head = first(children(head))
    end
    return kind(head) == K"Identifier" ? head : nothing
end

"Whether `node` declares a type: a struct, an abstract type or a primitive type."
function _is_type_declaration(node::SyntaxNode)::Bool
    return kind(node) in KSet"struct abstract primitive"
end

"Add the name and the value of each constant that the `const` node has to `definitions`."
function _add_definitions!(
        definitions::Vector{Tuple{String, SyntaxNode}}, const_node::SyntaxNode
    )::Nothing
    for assignment in constant_assignments(const_node)
        name = alias_name(assignment)
        if !isnothing(name)
            value = last(children(assignment))
            push!(definitions, (string(name), value))
        end
    end
    return nothing
end

"""
The identifier that the assignment `node` gives a name to, or nothing if it defines no
single name: `A` in `A = 1`, `A::Type = Int` and `A{T} = Vector{T}`, and nothing in
`A, B = 1, 2`, `a.b = 1` and `a[1] = 1`.
"""
function alias_name(node::SyntaxNode)::NullableNode
    return numchildren(node) == 2 ? _alias_name(first(children(node))) : nothing
end

"""
Whether `node` is an assignment with two sides that a `const` has, or that the `global` has
in `const global A = 1`.
"""
function _is_constant_assignment(node::SyntaxNode)::Bool
    parent = node.parent
    if !is_assignment(node) || numchildren(node) != 2 || isnothing(parent)
        return false
    end
    return is_constant(node) || is_constant(parent) || _is_constant_global(parent)
end

"Whether `node` is the `global` of `const global A = 1`."
function _is_constant_global(node::SyntaxNode)::Bool
    return kind(node) == K"global" && !isnothing(node.parent) && is_constant(node.parent)
end

"""
The identifier that is the name of the constant that the target of an assignment defines,
or nothing if it defines no single name: `A` in `A`, `A::Type` and `A{T}`, and nothing in
`A, B`, `a.b` and `a[1]`.
"""
function _alias_name(target::SyntaxNode)::NullableNode
    if kind(target) == K"Identifier"
        return target
    elseif kind(target) in KSet":: curly" && haschildren(target)
        return _alias_name(first(children(target)))
    end
    return nothing
end

"""
Whether `value` is a type, as far as the syntax and the `known` names say, see
`known_type_names`.
"""
function is_known_type(value::SyntaxNode, known::Set{String})::Bool
    if kind(value) == K"curly"
        return true
    elseif kind(value) == K"where" && haschildren(value)
        return is_known_type(first(children(value)), known)
    elseif kind(value) == K"Identifier"
        return string(value) in BASE_TYPE_NAMES || string(value) in known
    elseif kind(value) == K"." && numchildren(value) == 2
        return _is_base_type(value)
    end
    return false
end

"Whether `value` is a type of `BASE_TYPE_NAMES` qualified with its module, as `Base.Int`."
function _is_base_type(value::SyntaxNode)::Bool
    module_name, name = children(value)
    if kind(module_name) != K"Identifier" || kind(name) != K"Identifier"
        return false
    end
    return string(module_name) in ("Base", "Core") && string(name) in BASE_TYPE_NAMES
end

"The root of the tree that `node` is in."
function _root(node::SyntaxNode)::SyntaxNode
    parents = ancestors(node)
    return isempty(parents) ? node : last(parents)
end

end # module TypeAliasHelpers
