module UseIsapproxForComparingFloatingPointValues

using ...FloatingPointHelpers: is_float_expression
using ...Properties: infix_operator_name
using ...SyntaxNodeHelpers: extract_special_value

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "use-isapprox-for-comparing-floating-point-values"
Analysis.severity(::Check) = 2
Analysis.synopsis(::Check) = "Use isapprox for comparing floating point values"

"The operators that compare for equality: `!=` and `≠` are the same operator."
const EQUALITY_OPERATORS = ("==", "!=", "≠")

is_equality_comparison(node::SyntaxNode)::Bool =
    kind(node) == K"call" && infix_operator_name(node) ∈ EQUALITY_OPERATORS

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_equality_comparison, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report the comparison `node` if one of its operands is a floating-point number, as far as the
code shows. The comparison with `NaN` or `Inf` is the business of `use-isnan-to-check-for-nan`
and `use-isinf-to-check-for-infinite`, and `isapprox` is not the answer to it.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    lhs, _, rhs = children(node)
    operands = (lhs, rhs)
    if any(operand -> !isnothing(extract_special_value(operand)), operands)
        return nothing
    end
    if any(is_float_expression, operands)
        report_violation(ctxt, this, node, synopsis(this))
    end
    return nothing
end

end # module UseIsapproxForComparingFloatingPointValues
