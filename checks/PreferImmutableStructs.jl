module PreferImmutableStructs

using JuliaSyntax: is_dotted, is_leaf
using ...Properties: get_struct_field_names, get_struct_fields, get_struct_name, inside,
    is_mutable_struct, is_quoted_code, is_root_node
using ...SyntaxNodeHelpers: find_descendants, get_assigned_field_names

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "prefer-immutable-structs"
Analysis.severity(::Check) = 6
Analysis.synopsis(::Check) = "Immutable structs are preferred over mutable structs."

"Functions that change a field of a struct without the syntax `point.x = value`."
const FIELD_SETTERS = ("setfield!", "setproperty!")

# The rule needs the whole file: whether a struct needs to be mutable depends on the code
# that uses it. So the check runs once, on the root node.
function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, root -> _check(this, ctxt, root))
    return nothing
end

"""
Report the mutable structs in the file that need no mutability: those that have fields,
none of which is declared `const` or `@atomic`, and none of which is assigned anywhere in
the file.

Fields are matched by name only, as there is no type information: `point.x = value` counts
as a change of the field `x` of every struct in the file. This favours not reporting.
"""
function _check(this::Check, ctxt::AnalysisContext, root::SyntaxNode)::Nothing
    mutable_structs = find_descendants(is_mutable_struct, root)
    structs = filter(n -> !inside(n, is_quoted_code), mutable_structs)
    # Without type information there is no telling which struct `setfield!` changes.
    if isempty(structs) || !isempty(find_descendants(_is_field_setter, root))
        return nothing
    end
    assigned = _assigned_fields(root)
    for node in structs
        names = get_struct_field_names(node)
        if !isempty(names) && isdisjoint(names, assigned) &&
                !any(_is_deliberate_modifier, get_struct_fields(node))
            name = get_struct_name(node)
            report_violation(ctxt, this, name,
                "Struct '$name' is mutable but none of its fields is changed in this " *
                "file; consider making it an immutable 'struct'.")
        end
    end
    return nothing
end

"Whether the node is `setfield!` or `setproperty!`, possibly qualified (`Base.setfield!`)."
function _is_field_setter(node)::Bool
    return kind(node) == K"Identifier" && string(node) in FIELD_SETTERS
end

"""
The names of the fields that are assigned, in the whole tree below `root`. Broadcast
assignments (`point.x .= v`, `point.x .+= v`) are not included, as they change the contents
of `x`, not `x` itself.
"""
function _assigned_fields(root::SyntaxNode)::Set{String}
    assignments = find_descendants(_is_reassignment, root)
    names = [get_assigned_field_names(first(children(a))) for a in assignments]
    return Set(Iterators.flatten(names))
end

"""
Whether the node is an assignment that gives a new value to its left-hand side. A bare
operator, as in `:(=)` or `:(+=)`, has the same kind but is a token without operands.
"""
function _is_reassignment(node)::Bool
    return kind(node) in KSet"= op=" && !is_leaf(node) && !is_dotted(node)
end

"""
Whether the field declaration is `const`, which is the accepted way to be partially
immutable, or `@atomic`, which only makes sense in a field that is changed.
"""
function _is_deliberate_modifier(field::SyntaxNode)::Bool
    return kind(field) == K"const" ||
        (kind(field) == K"macrocall" && string(first(children(field))) == "@atomic")
end

end # module PreferImmutableStructs
