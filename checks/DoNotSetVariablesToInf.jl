module DoNotSetVariablesToInf

using ...SpecialValueHelpers: report_special_assignments
using ...SyntaxNodeHelpers: INF_VALUES

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "do-not-set-variables-to-inf"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Do not set variables to Inf, Inf16, Inf32 or Inf64"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    report_special_assignments(this, ctxt, INF_VALUES)
    return nothing
end

end # module DoNotSetVariablesToInf
