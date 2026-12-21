module UseIsnanToCheckForNan

using ...Properties: is_eq_neq_comparison
using ...SyntaxNodeHelpers

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "use-isnan-to-check-for-nan"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Use isnan to check for not-a-number values"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_eq_neq_comparison, node -> begin
        apply_to_operands(node, node -> begin
            if extract_special_value(node) ∈ SyntaxNodeHelpers.NAN_VALUES
                report_violation(ctxt, this, node, SYNOPSIS)
            end
        end)
    end)
    return nothing
end

end # module UseIsnanToCheckForNan
