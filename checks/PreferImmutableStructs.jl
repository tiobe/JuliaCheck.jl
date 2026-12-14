module PreferImmutableStructs

using JuliaSyntax: is_dotted, is_leaf
using ...Properties: get_struct_field_names, get_struct_members, get_struct_name,
    is_eval_call, is_mutable_struct, is_root_node
using ...SyntaxNodeHelpers: ancestors, find_descendants, get_assigned_field_names

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "prefer-immutable-structs"
Analysis.severity(::Check) = 6
Analysis.synopsis(::Check) = "Immutable structs are preferred over mutable structs."

"Functions that change a field of a struct without the syntax `x.field = value`."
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

Fields are matched by name only, as there is no type information: `x.f = value` counts as
a change of the field `f` of every struct in the file. This favours not reporting.
"""
function _check(this::Check, ctxt::AnalysisContext, root::SyntaxNode)::Nothing
    structs = filter(!_is_in_quoted_code, find_descendants(is_mutable_struct, root))
    # Without type information there is no telling which struct `setfield!` changes.
    if isempty(structs) || !isempty(find_descendants(_is_field_setter, root))
        return nothing
    end
    assigned = _assigned_fields(root)
    for node in structs
        fields = get_struct_field_names(node)
        if isempty(fields) || _has_deliberate_field_modifier(node) ||
                !isdisjoint(fields, assigned)
            continue
        end
        name = get_struct_name(node)
        report_violation(ctxt, this, something(name, node),
            "Struct '$(something(name, ""))' is mutable but none of its fields is changed" *
            " in this file; consider making it an immutable 'struct'.")
    end
    return nothing
end

"Whether the node is `setfield!` or `setproperty!`, possibly qualified (`Base.setfield!`)."
function _is_field_setter(node)::Bool
    return kind(node) == K"Identifier" && string(node) in FIELD_SETTERS
end

"Code in `quote` and `@eval` is not a definition in this file but a template."
function _is_in_quoted_code(node::SyntaxNode)::Bool
    return any(a -> kind(a) == K"quote" || is_eval_call(a), ancestors(node))
end

"""
The names of the fields that are assigned, in the whole tree below `root`. Broadcast
assignments (`x.f .= v`, `x.f .+= v`) are not included, as they change the contents of `f`
but not `f`.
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
Whether a field of the struct is declared `const`, which is the accepted way to be
partially immutable, or `@atomic`, which only makes sense in a field that is changed.
Either may have a docstring in front.
"""
function _has_deliberate_field_modifier(struct_node::SyntaxNode)::Bool
    return any(get_struct_members(struct_node)) do member
        declaration = kind(member) == K"doc" ? last(children(member)) : member
        return kind(declaration) == K"const" || _is_atomic_declaration(declaration)
    end
end

function _is_atomic_declaration(node::SyntaxNode)::Bool
    return kind(node) == K"macrocall" && string(first(children(node))) == "@atomic"
end

end # module PreferImmutableStructs
