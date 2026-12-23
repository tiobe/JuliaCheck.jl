module UseIsnothingToCheckForNothingValues

include("_common.jl")

using ...Properties: is_equality_comparison
using ...SpecialValueHelpers: report_special_comparisons

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "use-isnothing-to-check-for-nothing-values"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Use isnothing to check variables for nothing"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    report_special_comparisons(this, ctxt, is_equality_comparison, Set(["nothing"]))
    return nothing
end

end # module UseIsnothingToCheckForNothingValues
