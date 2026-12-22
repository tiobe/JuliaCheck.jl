module UseIsnothingToCheckForNothingValues

include("_common.jl")

using ...Properties: is_equality_comparison
using ...SyntaxNodeHelpers: apply_to_operands, extract_special_value

struct Check <: Analysis.Check end
Analysis.id(::Check) = "use-isnothing-to-check-for-nothing-values"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Use isnothing to check variables for nothing"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_equality_comparison, node -> begin
        apply_to_operands(node, node -> begin
            if extract_special_value(node) == "nothing"
                report_violation(ctxt, this, node, synopsis(this))
            end
        end)
    end)
    return nothing
end

end # module UseIsnothingToCheckForNothingValues
