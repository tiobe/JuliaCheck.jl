"What the rules about special values, like `Inf` and `NaN`, have in common."
module SpecialValueHelpers

using JuliaSyntax: SyntaxNode, children, numchildren
using ..Analysis: Analysis, AnalysisContext, register_syntaxnode_action, report_violation
using ..Properties: is_assignment
using ..SyntaxNodeHelpers: apply_to_operands, extract_special_value

export report_special_assignments, report_special_comparisons

"""
Make `check` report each assignment whose value is one of `values`, like `x = NaN`. The
report is on the value, with the synopsis of the check.
"""
function report_special_assignments(
        check::Analysis.Check, ctxt::AnalysisContext, values::Set{String}
    )::Nothing
    register_syntaxnode_action(ctxt, is_assignment, node -> begin
        if numchildren(node) != 2
            @debug "Assignment with $(numchildren(node)) children instead of 2."
            return
        end
        value = children(node)[2]
        if extract_special_value(value) ∈ values
            report_violation(ctxt, check, value, Analysis.synopsis(check))
        end
    end)
    return nothing
end

"""
Make `check` report each operand of a comparison that is one of `values`, like the `NaN` of
`x == NaN`, with the synopsis of the check. Which comparisons count is said by
`is_comparison`: `is_eq_neq_comparison`, or `is_equality_comparison` to leave `===` and
`!==` alone.
"""
function report_special_comparisons(
        check::Analysis.Check, ctxt::AnalysisContext, is_comparison::Function, values::Set{String}
    )::Nothing
    register_syntaxnode_action(ctxt, is_comparison, node -> begin
        apply_to_operands(node, operand -> begin
            if extract_special_value(operand) ∈ values
                report_violation(ctxt, check, operand, Analysis.synopsis(check))
            end
        end)
    end)
    return nothing
end

end # module SpecialValueHelpers
