module UseEachindexToIterateIndices

include("_common.jl")

using JuliaSyntax: sourcetext
using ...IterationHelpers: one_based_range_end
using ...Properties: NullableString, get_iteration_parts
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

    loop_var, loop_expr = get_iteration_parts(for_node)
    if isnothing(loop_var)
        return nothing
    end
    message = _message(loop_expr)
    if isnothing(message) # Not a range over all indices of a collection
        return nothing
    end

    for ref in find_descendants(n -> kind(n) == K"ref", for_node)
        if length(ref.children) == 2 && kind(ref.children[2]) == K"Identifier"
            index_var = ref.children[2] # Take the `index` in collection[index]

            # Do simple name resolution to check whether the loop variable is used as index variable
            if string(loop_var) == string(index_var)
                report_violation(ctxt, this, loop_expr, message)

                # Return so that we report at most one violation per 'for' node
                return
            end
        end

    end
    return nothing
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
