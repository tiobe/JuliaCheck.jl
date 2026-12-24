module PreferConstVariablesOverNonConstGlobalVariables

using ...Properties: is_assignment, is_global_decl, is_constant
using ...SyntaxNodeHelpers: get_all_assignees, ancestors, is_scope_construct

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "prefer-const-variables-over-non-const-global-variables"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Prefer const variables over non-const global variables"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> is_global_decl(n) && is_assignment(n),
        node -> begin
        lhs = first(children(node))
        # Exclude mutation (field assignment `A.x = 1` or array mutation `A[i] = 1`)
        if kind(lhs) in KSet". ref"
            return nothing
        end
        glob_vars = get_all_assignees(node)
        for glob_var in glob_vars
            if !isnothing(glob_var) && !_has_const_annotation(glob_var)
                report_violation(ctxt, this, glob_var,
                    "Consider making global variable '$glob_var' a const.")
            end
        end
    end)
    return nothing
end

function _has_const_annotation(node::SyntaxNode)::Bool
    ancs = ancestors(node)
    head = ancs[1:something(findfirst(is_scope_construct, ancs), length(ancs))]
    return any(is_constant, head)
end

end # module PreferConstVariablesOverNonConstGlobalVariables
