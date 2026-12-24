module FunctionsInBooleanExpressions

using ...Properties: is_boolean_operator
using ...SyntaxNodeHelpers: calls_function, chained_operators, is_chain_head
using ...WhitespaceHelpers: operator_token_range

include("_common.jl")

"""
The check has one option, `pure_functions`: the names of functions that change nothing, so
that it does not matter whether they are called. A call of one of them does not count.
Set it from the command line with
`--option functions-in-boolean-expressions:pure_functions=isempty+Base.isodd`.
"""
struct Check <: Analysis.AbstractCheck
    pure_functions::Vector{String}

    Check(; pure_functions::Vector{String}=String[]) = new(pure_functions)
end

Analysis.id(::Check) = "functions-in-boolean-expressions"
Analysis.severity(::Check) = 5
Analysis.options(::Type{Check}) = (pure_functions=Vector{String},)
Analysis.synopsis(::Check) =
    "Only one boolean operator is allowed if the expression calls one or more functions"

"The most boolean operators (`&&` and `||`) an expression that calls a function may have."
const MAX_BOOLEAN_OPERATORS_WITH_CALLS = 1

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    # Look at the boolean expression as a whole, so check its head only.
    register_syntaxnode_action(ctxt, n -> is_chain_head(n, is_boolean_operator), n -> begin
        _check(this, ctxt, n)
    end)
    return nothing
end

"""
Report a boolean expression that calls a function that is not pure and combines more than
`MAX_BOOLEAN_OPERATORS_WITH_CALLS` operators, at the first operator that is one too many.

`&&` and `||` skip the rest of the expression once its result is known, so a function in it
may or may not be called. The expression is made of the operators that are operands of each
other, as in `avoid-complicated-boolean-expressions`: `(a || b) && c` counts two, and
parentheses are not needed to count. A boolean expression inside a call or an index is an
expression of its own. The function can be anywhere in the expression, also in the operand
that is always evaluated, the first one.
"""
function _check(this::Check, ctxt::AnalysisContext, head::SyntaxNode)::Nothing
    operators = chained_operators(head, is_boolean_operator)
    if length(operators) > MAX_BOOLEAN_OPERATORS_WITH_CALLS &&
            calls_function(head, this.pure_functions)
        ranges = sort!(map(operator_token_range, operators); by=first)  # In source order.
        found = length(operators)
        report_violation(ctxt, this, ranges[MAX_BOOLEAN_OPERATORS_WITH_CALLS+1],
            "This boolean expression calls a function and has $found boolean operators, " *
            "but the limit is $MAX_BOOLEAN_OPERATORS_WITH_CALLS.")
    end
    return nothing
end

end # module FunctionsInBooleanExpressions
