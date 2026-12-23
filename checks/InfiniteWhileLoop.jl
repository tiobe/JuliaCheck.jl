module InfiniteWhileLoop

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "infinite-while-loop"
Analysis.severity(::Check) = 5
Analysis.synopsis(::Check) = "Do not use while true"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(
        ctxt, n -> kind(n) == K"while", n -> _check_while_node(this, ctxt, n)
    )
    return nothing
end

function _check_while_node(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    if numchildren(node) == 0
        @debug "While loop without a condition, skipping check." node
        return nothing
    end
    condition = children(node)[1]
    if kind(condition) == K"Bool" && string(condition) == "true"
        report_violation(ctxt, this, condition,
            "Implement a proper stop criterion for this while loop.")
    end

    return nothing
end

end # module InfiniteWhileLoop
