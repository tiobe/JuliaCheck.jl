module PipingLimitExceeded

using JuliaSyntax: byte_range
using ...Properties: infix_operator_name, is_operator
using ...SyntaxNodeHelpers: chained_operators, is_chain_head, leftmost_operand

include("_common.jl")

struct Check <: Analysis.Check end
Analysis.id(::Check) = "piping-limit-exceeded"
Analysis.severity(::Check) = 3
function Analysis.synopsis(::Check)::String
    return "Limit the number of function chaining operators to two per expression"
end

"The most pipe operators (`|>` and `.|>`) that an expression may chain."
const MAX_PIPES = 2

"The kinds of node that are a value, as opposed to the result of a function call."
const VALUE_KINDS = KSet"""
    Identifier Bool char string cmdstring quote ::
    vect hcat vcat ncat comprehension tuple curly juxtapose
"""

"The kinds of node that access a part of another node: an index or a field."
const ACCESS_KINDS = KSet"ref ."

"The kinds of node that are a number, which is a value too."
const NUMBER_KINDS = KSet"Integer BinInt OctInt HexInt Float Float32"

_is_pipe(node::SyntaxNode)::Bool = infix_operator_name(node) == "|>"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    # Look at the chain as a whole, so check its head only.
    register_syntaxnode_action(ctxt, n -> is_chain_head(n, _is_pipe), node -> begin
        _check(this, ctxt, node)
    end)
    return nothing
end

"""
Report a chain of more than `MAX_PIPES` pipe operators, at the first operator that is one
too many. Report a chain that starts with a value, like `my_var |> println`, at its first
operator.
"""
function _check(this::Check, ctxt::AnalysisContext, head::SyntaxNode)::Nothing
    pipes = chained_operators(head, _is_pipe)
    operators = sort!(map(_operator_range, pipes); by=first)  # In source code order.

    # The first operator comes before the one that is one too many: report in that order.
    if _is_value(leftmost_operand(head, _is_pipe))
        report_violation(ctxt, this, operators[1],
            "Do not use a pipe to pass a value to a function: start with a function " *
            "call, or pass the value as an argument.")
    end
    if length(pipes) > MAX_PIPES
        report_violation(ctxt, this, operators[MAX_PIPES+1],
            "This expression chains $(length(pipes)) pipe operators, " *
            "but the limit is $MAX_PIPES.")
    end
    return nothing
end

"The byte range of the operator of a pipe, including the dot of `.|>`."
function _operator_range(pipe::SyntaxNode)::UnitRange{Int}
    operator = byte_range(children(pipe)[2])
    if kind(pipe) == K"dotcall"
        return (first(operator) - 1):last(operator)
    end
    return operator
end

"""
Whether `node` is a value, and not the result of a function call. These are values:
- an identifier, or a number, character, string, command or symbol literal;
- a tuple, an array literal such as `[1, 2]`, `[1 2]` or `[1; 2]`, or a comprehension;
- a type assertion or a parametric type;
- a juxtaposition such as `2x` or `1im`, which is a multiplication;
- an operator call such as `a + b` or `1:3`;
- a field access or an index, like `a.b` or `a[1]`, when what it accesses is a value, so
  `a.b[1]` is, and `f(a)[1]` and `@m(a).b` are not: they start with a call.
What is not listed counts as a call, such as a macro call, so that it is not reported.
"""
function _is_value(node::SyntaxNode)::Bool
    if kind(node) ∈ ACCESS_KINDS
        return _is_value(first(children(node)))
    end
    is_operator_call = kind(node) ∈ KSet"call dotcall" && is_operator(node)
    return kind(node) ∈ VALUE_KINDS || kind(node) ∈ NUMBER_KINDS || is_operator_call
end

end # module PipingLimitExceeded
