module UseIsnanToCheckForNan

using ...Properties: is_eq_neq_comparison
using ...SpecialValueHelpers: report_special_comparisons
using ...SyntaxNodeHelpers: NAN_VALUES

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "use-isnan-to-check-for-nan"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Use isnan to check for not-a-number values"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    report_special_comparisons(this, ctxt, is_eq_neq_comparison, NAN_VALUES)
    return nothing
end

end # module UseIsnanToCheckForNan
