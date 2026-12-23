module UseIsinfToCheckForInfinite

using ...Properties: is_eq_neq_comparison
using ...SpecialValueHelpers: report_special_comparisons
using ...SyntaxNodeHelpers: INF_VALUES

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "use-isinf-to-check-for-infinite"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Use isinf to check for infinite values"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    report_special_comparisons(this, ctxt, is_eq_neq_comparison, INF_VALUES)
    return nothing
end

end # module UseIsinfToCheckForInfinite
