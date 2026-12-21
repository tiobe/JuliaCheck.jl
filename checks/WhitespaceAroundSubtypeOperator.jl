module WhitespaceAroundSubtypeOperator

using JuliaSyntax: byte_range, is_leaf, is_prefix_op_call, sourcetext
using ...WhitespaceHelpers: NullableRange, find_whitespace_range, follows_comma,
    infix_operator_range, operator_token_range

include("_common.jl")

struct Check <: Analysis.Check end
Analysis.id(::Check) = "whitespace-around-subtype-operator"
Analysis.severity(::Check) = 8

"The synopsis of the rule."
const SYNOPSIS = "Incorrect spacing around <:, the subtype operator"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, _is_subtype_operator, n -> _check(this, ctxt, n))
    return nothing
end

"""
Whether the node is a use of `<:` as an operator: `A <: B` and `<:B` are nodes of their
own. In a chain like `A <: T <: B` the operators are leaves of a `comparison`. Any other
leaf `<:` is the operator used as a function, as in `(<:)(A, B)`.
"""
function _is_subtype_operator(node::SyntaxNode)::Bool
    if is_leaf(node)
        return sourcetext(node) == "<:" && kind(node.parent) == K"comparison"
    end
    return kind(node) == K"<:"
end

"""
Report a `<:` that is not surrounded as required: by one space on each side when it is an
infix operator (`T <: Real`), and by no whitespace when it is a unary one (`{<:Real}`).
Whitespace that contains a line break is not checked.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    operator = _operator_range(node)
    if isnothing(operator)
        return nothing
    end
    code = node.source.code
    before = find_whitespace_range(code, first(operator); forward=false)
    after = find_whitespace_range(code, last(operator))
    is_unary = is_prefix_op_call(node)
    ok_before = _is_spaced_correctly(code, before, is_unary, true)
    ok_after = _is_spaced_correctly(code, after, is_unary, false)
    if !ok_before || !ok_after
        # An empty range of whitespace has no position of its own: underline the operator.
        start = ok_before || isempty(before) ? first(operator) : first(before)
        stop = ok_after || isempty(after) ? last(operator) : last(after)
        report_violation(ctxt, this, start:stop, is_unary ?
            "Omit whitespace around the unary subtype operator <:" :
            "Use exactly one space on each side of the subtype operator <:")
    end
    return nothing
end

function _operator_range(node::SyntaxNode)::NullableRange
    if is_leaf(node)
        return byte_range(node)
    end
    return is_prefix_op_call(node) ? operator_token_range(node) : infix_operator_range(node)
end

"""
Whether the whitespace `run` before or after the operator is as required: no whitespace for
a unary `<:`, except after a comma, as in `Dict{<:K, <:V}`, and exactly one space for an
infix one. A run with a line break is always fine.
"""
function _is_spaced_correctly(
    code::AbstractString,
    run::UnitRange{Int},
    is_unary::Bool,
    is_before::Bool
)::Bool
    if !isempty(run) && '\n' in code[run]
        return true
    elseif is_unary
        return isempty(run) || (is_before && follows_comma(code, first(run)))
    end
    return !isempty(run) && code[run] == " "
end

end # module WhitespaceAroundSubtypeOperator
