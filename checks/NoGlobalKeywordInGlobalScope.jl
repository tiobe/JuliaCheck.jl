module NoGlobalKeywordInGlobalScope

using ...SyntaxNodeHelpers: is_in_global_scope
using ...WhitespaceHelpers: range_without_leading_whitespace

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "no-global-keyword-in-global-scope"
Analysis.severity(::Check) = 8
Analysis.synopsis(::Check) = "The keyword 'global' should not be used in global scope."

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"global" && is_in_global_scope(n),
        node -> begin
        _check(this, ctxt, node)
    end)
    return nothing
end

"""
Report the keyword `global` of a statement that is in global scope. This covers the keyword
on either side of `const`: `global const X = 1` as well as `const global X = 1`.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    keyword_start = first(range_without_leading_whitespace(node))
    keyword = keyword_start:(keyword_start + ncodeunits("global") - 1)
    report_violation(ctxt, this, keyword,
        "Do not use the keyword 'global' in global scope; the variable is global already.")
    return nothing
end

end # module NoGlobalKeywordInGlobalScope
