module PreferImmutableStructs

using JuliaSyntax: is_leaf
using ...Properties: get_macro_name, get_struct_field_names, get_struct_fields,
    get_struct_name,
    inside, is_broadcasting, is_interpolated, is_mutable_struct, is_quoted_code,
    is_root_node
using ...SyntaxNodeHelpers: find_descendants, get_assigned_field_names

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "prefer-immutable-structs"
Analysis.severity(::Check) = 6
Analysis.synopsis(::Check) = "Immutable structs are preferred over mutable structs"

"""
Functions that need a mutable object, or change a field of one, without saying which. The
struct is not in their definition, only in the code that calls them:

- `setfield!` and `setproperty!` change a field without the syntax `point.x = value`, and so
  do their variants that modify, swap, replace or set once. They do not need an `@atomic`
  field.
- `finalizer` and `pointer_from_objref` fail on an immutable struct, as the object needs an
  identity: `finalizer(close, handle)` is the usual way to release a resource.
"""
const NEED_MUTABILITY = (
    "setfield!", "modifyfield!", "swapfield!", "replacefield!", "setfieldonce!",
    "setproperty!", "modifyproperty!", "swapproperty!", "replaceproperty!",
    "setpropertyonce!",
    "finalizer", "pointer_from_objref",
)

# The rule needs the whole file: whether a struct needs to be mutable depends on the code
# that uses it. So the check runs once, on the root node.
function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, root -> _check(this, ctxt, root))
    return nothing
end

"""
Report the mutable structs in the file that need no mutability: those that have fields,
none of which is declared `const` or `@atomic`, and none of which is assigned anywhere in
the file. A file that uses one of the `NEED_MUTABILITY` functions is not checked.

Fields are matched by name only, as there is no type information: `point.x = value` counts
as a change of the field `x` of every struct in the file. This favours not reporting.

Examples, for a file that has these structs:
* `mutable struct Wafer; diameter::Float64; end` is reported: nothing assigns `diameter`.
* The same struct is not reported if the file has `wafer.diameter = 300.0`.
* `mutable struct Employee; const id::Int; salary::Int; end` and `mutable struct Token end`
  are not reported: a `const` field is deliberate, and a struct without fields is an
  identity.
* A struct in `quote ... end`, in `@eval` or `Base.@eval`, and a struct with an interpolated
  name, as in `@generate mutable struct \$T ... end`, are templates, so they are not
  reported.
"""
function _check(this::Check, ctxt::AnalysisContext, root::SyntaxNode)::Nothing
    mutable_structs = find_descendants(is_mutable_struct, root)
    structs = filter(n -> !inside(n, is_quoted_code), mutable_structs)
    # Without type information there is no telling which struct these functions are used on.
    if isempty(structs) || !isempty(find_descendants(_is_mutability_needing_call, root))
        return nothing
    end
    assigned = _assigned_fields(root)
    for node in structs
        name = get_struct_name(node)
        # In `struct $T`, the name is only known when the template is expanded.
        if isnothing(name) || is_interpolated(name)
            continue
        end
        names = get_struct_field_names(node)
        if !isempty(names) && isdisjoint(names, assigned) &&
                !any(_is_deliberate_modifier, get_struct_fields(node))
            report_violation(ctxt, this, name,
                "Struct '$name' is mutable but none of its fields is changed in this " *
                "file; consider making it an immutable 'struct'.")
        end
    end
    return nothing
end

"""
Whether the node names one of the `NEED_MUTABILITY` functions, possibly qualified.

Examples:
* The `setfield!` of `setfield!(counter, :n, 1)` and of `Base.setfield!(counter, :n, 1)` is.
* The `finalizer` of `finalizer(close, handle)` is.
* The `push!` of `push!(items, 1)` is not.
"""
function _is_mutability_needing_call(node)::Bool
    return kind(node) == K"Identifier" && string(node) in NEED_MUTABILITY
end

"""
The names of the fields that are assigned, in the whole tree below `root`, including the
variable of a `for` loop. Broadcast assignments (`point.x .= v`, `point.x .+= v` and
`@. point.x = v`) are not included, as they change the contents of `x`, not `x` itself.

Examples, for a file with these statements:
* `point.x = 1` and `point.x += 1` give `"x"`.
* `point.x, total = 1, 2` gives `"x"`, and `for line.slope in 1:3` gives `"slope"`.
* `point.coordinates[1] = 1` and `point.coordinates .= 1` give nothing: they change the
  contents of the field `coordinates`, not the field.
"""
function _assigned_fields(root::SyntaxNode)::Set{String}
    assignments = find_descendants(_is_reassignment, root)
    names = [get_assigned_field_names(first(children(a))) for a in assignments]
    return Set(Iterators.flatten(names))
end

"""
Whether the node is an assignment that gives a new value to its left-hand side: `=`, an
updating assignment such as `+=`, or the `in` of a `for` loop or a comprehension, as in
`for point.x in 1:3`, which assigns the loop variable on each pass. A loop is not parsed as
an `=`. A bare operator, as in `:(=)` or `:(+=)`, has the same kind but is a token without
operands, and so is the operator `in` of an expression like `x in values`. Only the `in` of
a loop has an `iteration` as parent.

Examples:
* `point.x = 1`, `point.x += 1` and the `in` of `for point.x in 1:3` are reassignments.
* `point.x .= 1` and `@. point.x = 1` are not: they are broadcast, they change the contents
  of `x`.
* The `=` of `:(=)` and the `in` of `x in values` are not: they are tokens without operands.
"""
function _is_reassignment(node)::Bool
    if kind(node) == K"in"
        return !is_leaf(node) && !isnothing(node.parent) &&
            kind(node.parent) == K"iteration"
    end
    return kind(node) in KSet"= op=" && !is_leaf(node) && !is_broadcasting(node)
end

"""
Whether the field declaration is `const`, which is the accepted way to be partially
immutable, or `@atomic`, which only makes sense in a field that is changed.

Examples:
* `const id::Int`, `@atomic hits::Int` and `Base.@atomic hits::Int` are deliberate.
* `salary::Int` and `@nospecialize salary` are not: a plain field, and another macro.
"""
function _is_deliberate_modifier(field::SyntaxNode)::Bool
    return kind(field) == K"const" || get_macro_name(field) == "@atomic"
end

end # module PreferImmutableStructs
