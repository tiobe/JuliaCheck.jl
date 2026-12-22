module UseEachindexToIterateIndices

include("_common.jl")

using JuliaSyntax: sourcetext
using ...IterationHelpers: iteration_specifications, one_based_range_end
using ...Properties: NullableString
using ...SyntaxNodeHelpers: find_descendants

struct Check <: Analysis.Check end
Analysis.id(::Check) = "use-eachindex-to-iterate-indices"
Analysis.severity(::Check) = 5
Analysis.synopsis(::Check) =
    "Use eachindex() instead of a constructed range for iteration over a collection"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"for", node -> _check(this, ctxt, node))
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, for_node::SyntaxNode)::Nothing
    @assert kind(for_node) == K"for" "Expected a [for] node, got $(kind(for_node))."

    # There is more than one variable in `for i in 1:length(a), j in 1:length(b)`.
    for (loop_var, loop_expr) in iteration_specifications(for_node)
        message = _message(loop_expr)
        # The message is `nothing` for what is not a range over all indices of a collection.
        if !isnothing(message) && _is_used_as_index(loop_var, for_node)
            report_violation(ctxt, this, loop_expr, message)
        end
    end
    return nothing
end

"Whether a variable named as `loop_var` is the one index of an indexing expression in `for_node`."
function _is_used_as_index(loop_var::SyntaxNode, for_node::SyntaxNode)::Bool
    # Do simple name resolution: `index` in `collection[index]` has the name of the variable.
    return any(find_descendants(n -> kind(n) == K"ref", for_node)) do ref
        parts = children(ref)
        return length(parts) == 2 && kind(parts[2]) == K"Identifier" &&
            string(parts[2]) == string(loop_var)
    end
end

"""
What to report for a loop over `range_node`, or `nothing` if it is not a range over all the
indices of a collection: from 1, in steps of 1, to `length(x)`, `lastindex(x)` or
`size(x, d)`. The message names `x`, which is not always the collection that is indexed.
"""
function _message(range_node::SyntaxNode)::NullableString
    last_index = one_based_range_end(range_node)
    if isnothing(last_index) || kind(last_index) != K"call"
        return nothing
    end
    parts = children(last_index)
    callee = sourcetext(first(parts))
    if callee in ("length", "lastindex") && length(parts) == 2
        return "Use eachindex() instead of a constructed range for iteration over " *
            "collection '$(sourcetext(parts[2]))'"
    elseif callee == "size" && length(parts) == 3
        return "Use axes() instead of a constructed range for iteration over " *
            "a dimension of '$(sourcetext(parts[2]))'"
    end
    return nothing
end

end # module UseEachindexToIterateIndices
