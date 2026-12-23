module DoNotSetVariablesToNan

using ...SpecialValueHelpers: report_special_assignments
using ...SyntaxNodeHelpers: NAN_VALUES

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "do-not-set-variables-to-nan"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Do not set variables to NaN, NaN16, NaN32 or NaN64"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    report_special_assignments(this, ctxt, NAN_VALUES)
    return nothing
end

end # module DoNotSetVariablesToNan
