module NoWhitespaceAroundTypeOperators

using JuliaSyntax: first_byte, last_byte, is_prefix_op_call
using ...WhitespaceHelpers: follows_comma, range_without_leading_whitespace

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "no-whitespace-around-type-operators"
Analysis.severity(::Check) = 7

"The synopsis of the rule."
const SYNOPSIS = "Do not add whitespace around type operators"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, _is_type_assertion_or_constraint, n -> _check(this, ctxt, n))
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
Where a unary operator starts. After a comma, as in `Dict{<:K, <:V}`, JuliaSyntax includes
the whitespace before the operator in the node: that is the spacing of the comma, which is
the subject of another rule, and not whitespace around the operator.
"""
function _unary_operator_start(node::SyntaxNode)::Int
    if follows_comma(node.source.code, node.position)
        return first(range_without_leading_whitespace(node))
    end
    return node.position
end

function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    code = node.source.code
    if is_prefix_op_call(node)
        start = _unary_operator_start(node)
        last = first_byte(node.children[1])
    else
        if length(node.children) != 2
            @warn "Expected a node with two children, got [$(length(node.children))]." node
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
