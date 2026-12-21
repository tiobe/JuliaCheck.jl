module NestingOfConditionalStatements

include("_common.jl")

using ...Properties: is_flow_cntrl, is_stop_point

struct Check<:Analysis.Check end
Analysis.id(::Check) = "nesting-of-conditional-statements"
Analysis.severity(::Check) = 4

"The synopsis of the rule."
const SYNOPSIS = "Avoid deep nesting of conditional statements"

""" Violation is produced when nesting exceeds this threshold """
const MAX_ALLOWED_NESTING_LEVELS = 3

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_flow_cntrl, n -> _check(this, ctxt, n))
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    @assert is_flow_cntrl(node) "Expected a flow control node, got [$(kind(node))]."

    # Count the nesting level of conditional statements
    if _conditional_nesting_level(node) > MAX_ALLOWED_NESTING_LEVELS
        length_of_keyword = length(string(kind(node)))
        report_violation(ctxt, this, node,
            "This conditional expression is too deeply nested (deeper than $MAX_ALLOWED_NESTING_LEVELS levels)."
            ; offsetspan=(0, length_of_keyword)
            )
    end
    return nothing
end

function _conditional_nesting_level(node::SyntaxNode)::Int
    level = 0
    while !isnothing(node) && !is_stop_point(node)
        if is_flow_cntrl(node)
            level += 1
        end
        node = node.parent
    end
    return level
end

end # module NestingOfConditionalStatements
