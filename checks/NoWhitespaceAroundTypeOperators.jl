module NoWhitespaceAroundTypeOperators

using JuliaSyntax: first_byte, last_byte, is_prefix_op_call
using ...WhitespaceHelpers: operator_token_range

include("_common.jl")

"The characters that can be in front of a unary operator without whitespace in between."
const OPENING_BRACKETS = ('{', '(', '[')

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "no-whitespace-around-type-operators"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Do not add whitespace around type operators"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(
        ctxt, _is_type_assertion_or_constraint, n -> _check(this, ctxt, n)
    )
    return nothing
end

"""
Type assertions (`x::T`) and the unary forms of `<:` and `>:` (`{<:T}`). The infix forms
(`A <: B`) need whitespace around them, which `whitespace-around-subtype-operator` checks.
"""
function _is_type_assertion_or_constraint(node)::Bool
    return kind(node) == K"::" || (kind(node) in KSet"<: >:" && is_prefix_op_call(node))
end

"""
Where to look for whitespace from, for a unary operator: at the start of the node, which can
have whitespace in front of the operator, when that is inside an opening bracket, as in
`{ <:T}`, and at the operator otherwise. The whitespace is then not about the operator: it
follows a comma or `return`, or it is the indentation of a line.
"""
function _unary_operator_start(node::SyntaxNode, operator::Int)::Int
    code = node.source.code
    previous = findprev(!isspace, code, prevind(code, operator))
    if isnothing(previous) || !(code[previous] in OPENING_BRACKETS)
        return operator
    end
    return '\n' in code[previous:prevind(code, operator)] ? operator : node.position
end

function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    code = node.source.code
    if is_prefix_op_call(node)
        operator = operator_token_range(node)
        if isnothing(operator)
            return
        end
        start = _unary_operator_start(node, first(operator))
        last = first_byte(node.children[1])
    else
        if length(node.children) != 2
            @debug "Expected a node with two children, got [$(length(node.children))]." node
            return
        end
        start = nextind(code, last_byte(node.children[1]))
        last = prevind(code, first_byte(node.children[2]))
    end
    text_between = code[start:last]
    if any(isspace, text_between)
        linepos = source_location(node.source, start)
        report_violation(ctxt, this,
            linepos,
            range(start; length=length(text_between)),
            "Omit whitespace around this operator"
            )
    end
    return nothing
end

end # module NoWhitespaceAroundTypeOperators
