module UseIsapproxForComparingFloatingPointValues

using ...FloatingPointHelpers: infix_call, is_float_expression, qualified_name
using ...Properties: infix_operator_name
using ...SyntaxNodeHelpers: extract_special_value

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "use-isapprox-for-comparing-floating-point-values"
Analysis.severity(::Check) = 2

"The synopsis of the rule."
const SYNOPSIS = "Use isapprox for comparing floating point values"

"""
The message for a comparison with zero. The default tolerance of `isapprox` is relative, so
`isapprox(x, 0.0)` is true for no value but zero, as `x == 0.0` is: an absolute tolerance is needed.
"""
const ZERO_MESSAGE = "Use isapprox with an explicit atol for comparing floating point values with zero"

"The operators that compare for equality: `!=` and `≠` are the same operator."
const EQUALITY_OPERATORS = ("==", "!=", "≠")

"""
Whether `node` is a comparison of two operands for equality, like `x == 0.5`.

A chain of comparisons, like `x == 0.5 == y`, is not one: JuliaSyntax reads it as a node of its
own, a `comparison` and not a `call`, so it is not checked. It is rare.
"""
is_equality_comparison(node::SyntaxNode)::Bool =
    kind(node) == K"call" && infix_operator_name(node) ∈ EQUALITY_OPERATORS

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_equality_comparison, n -> _check(this, ctxt, n))
    return nothing
end

"""
Whether `node` is a zero that is written in the code: a number like `0`, `0.0` or `-0.0`, or a
call of `zero`, like `zero(Float64)` or `Base.zero(Float64)`.
"""
function _is_zero(node::SyntaxNode)::Bool
    if kind(node) == K"call"
        # The first child of an operator like `zero + 0.1`, or `zero + a + 0.1`, is an operand,
        # not the callee.
        return isnothing(infix_call(node)) &&
            qualified_name(first(children(node))) == "zero"
    end
    return node.val isa Number && iszero(node.val)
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
        message = any(_is_zero, operands) ? ZERO_MESSAGE : SYNOPSIS
        report_violation(ctxt, this, node, message)
    end
    return nothing
end

end # module UseIsapproxForComparingFloatingPointValues
