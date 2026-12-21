module AvoidComplicatedBooleanExpressions

using ...Properties: is_boolean_operator
using ...SyntaxNodeHelpers: chained_operators, is_chain_head
using ...WhitespaceHelpers: operator_token_range

include("_common.jl")

struct Check <: Analysis.Check end
Analysis.id(::Check) = "avoid-complicated-boolean-expressions"
Analysis.severity(::Check) = 4
function Analysis.synopsis(::Check)::String
    return "Limit the number of boolean operators to two per boolean expression"
end

"The most boolean operators (`&&` and `||`) that an expression may combine."
const MAX_BOOLEAN_OPERATORS = 2

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    # Look at the boolean expression as a whole, so check its head only.
    register_syntaxnode_action(ctxt, n -> is_chain_head(n, is_boolean_operator), n -> begin
        _check(this, ctxt, n)
    end)
    return nothing
end

"""
Report a boolean expression that combines more than `MAX_BOOLEAN_OPERATORS` operators,
at the first operator that is one too many.

An expression is made of the operators that are operands of each other, so `(a || b) && c`
counts two. A boolean expression inside a call or an index is an expression of its own.
Parentheses are not part of the syntax tree, and they are not needed to count.
"""
function _check(this::Check, ctxt::AnalysisContext, head::SyntaxNode)::Nothing
    operators = chained_operators(head, is_boolean_operator)
    if length(operators) > MAX_BOOLEAN_OPERATORS
        ranges = sort!(map(operator_token_range, operators); by=first)  # In source order.
        report_violation(ctxt, this, ranges[MAX_BOOLEAN_OPERATORS+1],
            "This boolean expression has $(length(operators)) boolean operators, " *
            "but the limit is $MAX_BOOLEAN_OPERATORS.")
    end
    return nothing
end

end # module AvoidComplicatedBooleanExpressions
