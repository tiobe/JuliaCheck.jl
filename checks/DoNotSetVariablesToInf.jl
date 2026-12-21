module DoNotSetVariablesToInf

using ...Properties: is_assignment
using ...SyntaxNodeHelpers

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "do-not-set-variables-to-inf"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Do not set variables to Inf, Inf16, Inf32 or Inf64"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_assignment, node -> begin
        if numchildren(node) != 2
            @debug "Assignment with $(numchildren(node)) children instead of 2."
            return
        end
        # Check if right-hand side is an Inf value
        rhs = children(node)[2]
        if extract_special_value(rhs) ∈ SyntaxNodeHelpers.INF_VALUES
            report_violation(ctxt, this, rhs, SYNOPSIS)
        end

    end)
    return nothing
end

end # module DoNotSetVariablesToInf
