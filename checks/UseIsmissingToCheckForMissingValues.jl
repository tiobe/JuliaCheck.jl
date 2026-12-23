module UseIsmissingToCheckForMissingValues

using ...Properties: is_equality_comparison
using ...SpecialValueHelpers: report_special_comparisons
using ...SyntaxNodeHelpers: MISSING_VALUES

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "use-ismissing-to-check-for-missing-values"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Use ismissing to check for missing values"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    report_special_comparisons(this, ctxt, is_equality_comparison, MISSING_VALUES)
    return nothing
end

end # module UseIsmissingToCheckForMissingValues
