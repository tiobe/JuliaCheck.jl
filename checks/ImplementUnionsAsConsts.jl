module ImplementUnionsAsConsts

using ...Properties: is_assignment, is_constant, is_union_decl

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "implement-unions-as-consts"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Implement Unions as const"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_union_decl, node -> begin
        _check_union(this, ctxt, node)
    end)
    return nothing
end

function _check_union(this::Check, ctxt::AnalysisContext, union::SyntaxNode)::Nothing
    @assert is_union_decl(union) "Expected a Union declaration, got $(kind(union))"
    if _is_value_of_const(union)
        # This seems to be a Union type declaration, so there is nothing to report.
        return nothing
    end
    report_violation(ctxt, this, union, "Declare this Union as a const type before using it.")
    return nothing
end

"""
Whether `union` is the value of a `const` assignment, as in `const MyUnion = Union{...}`.
Its `where` clauses are looked through, as in `const Optional = Union{T, Nothing} where T`,
where a `where` node is between the union and the assignment. The keyword `global` can be
before the `const`, and after it, `const global MyUnion = Union{...}`.
"""
function _is_value_of_const(union::SyntaxNode)::Bool
    value = union
    while !isnothing(value.parent) && kind(value.parent) == K"where" &&
            value === first(children(value.parent))
        value = value.parent
    end
    assignment = value.parent
    if isnothing(assignment) || !is_assignment(assignment) ||
            value !== children(assignment)[2]
        return false
    end
    parent = assignment.parent
    if isnothing(parent)
        return false
    end
    grandparent = parent.parent
    return is_constant(parent) ||
        (kind(parent) == K"global" && !isnothing(grandparent) && is_constant(grandparent))
end

end # module ImplementUnionsAsConsts

