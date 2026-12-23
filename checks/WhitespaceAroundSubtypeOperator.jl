module WhitespaceAroundSubtypeOperator

using JuliaSyntax: byte_range, is_leaf, is_prefix_op_call, sourcetext
using ...WhitespaceHelpers: NullableRange, find_whitespace_range,
    infix_operator_range

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "whitespace-around-subtype-operator"
Analysis.severity(::Check) = 8
Analysis.synopsis(::Check) = "Incorrect spacing around <:, the subtype operator"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, _is_subtype_operator, n -> _check(this, ctxt, n))
    return nothing
end

"""
Whether the node is a use of `<:` as an infix operator: `A <: B` is a node of its own. The
unary form, as in `{<:B}`, is left to `no-whitespace-around-type-operators`. In a chain like
`A <: T <: B` the operators are leaves of a `comparison`. Any other leaf `<:` is the
operator used as a function, as in `(<:)(A, B)`.
"""
function _is_subtype_operator(node::SyntaxNode)::Bool
    if is_leaf(node)
        return sourcetext(node) == "<:" && kind(node.parent) == K"comparison"
    end
    return kind(node) == K"<:" && !is_prefix_op_call(node)
end

"""
Report an infix `<:` that does not have exactly one space on each side. Whitespace that
contains a line break is not checked.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    operator = _operator_range(node)
    if isnothing(operator)
        return nothing
    end
    code = node.source.code
    before = find_whitespace_range(code, first(operator); forward=false)
    after = find_whitespace_range(code, last(operator))
    ok_before = _is_spaced_correctly(code, before)
    ok_after = _is_spaced_correctly(code, after)
    if !ok_before || !ok_after
        # An empty range of whitespace has no position of its own: underline the operator.
        start = ok_before || isempty(before) ? first(operator) : first(before)
        stop = ok_after || isempty(after) ? last(operator) : last(after)
        report_violation(ctxt, this, start:stop,
            "Use exactly one space on each side of the subtype operator <:")
    end
    return nothing
end

function _operator_range(node::SyntaxNode)::NullableRange
    return is_leaf(node) ? byte_range(node) : infix_operator_range(node)
end

"""
Whether the whitespace `run` before or after the operator is exactly one space. A run with a
line break is always fine.
"""
function _is_spaced_correctly(code::AbstractString, run::UnitRange{Int})::Bool
    return !isempty(run) && ('\n' in code[run] || code[run] == " ")
end

end # module WhitespaceAroundSubtypeOperator
