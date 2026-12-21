module UseParenthesesInCompoundBooleanExpressions

using ...Properties: is_boolean_operator
using ...WhitespaceHelpers: green_child_ranges

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "use-parentheses-in-compound-boolean-expressions"
Analysis.severity(::Check) = 4

"The synopsis of the rule."
const SYNOPSIS = "Use parentheses to clarify boolean expressions"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_boolean_operator, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report the operands of `node` that are a boolean expression with the other operator, like
the `a && b` in `a && b || c`, when they are not between parentheses.

`&&` goes before `||`, which is a constant source of bugs, so the parentheses show what is
meant. An operand that uses the same operator, like `a || b || c`, needs none.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    is_other_operator = c -> is_boolean_operator(c) && kind(c) != kind(node)
    for operand_range in green_child_ranges(node, is_other_operator)
        report_violation(ctxt, this, operand_range,
            "Use parentheses to show how this boolean expression is combined with " *
            "'$(kind(node))'.")
    end
    return nothing
end

end # module UseParenthesesInCompoundBooleanExpressions
