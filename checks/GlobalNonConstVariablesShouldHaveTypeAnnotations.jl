module GlobalNonConstVariablesShouldHaveTypeAnnotations

using ...Properties: first_child, is_constant, is_global_decl, haschildren, is_mod_toplevel

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "global-non-const-variables-should-have-type-annotations"
Analysis.severity(::Check) = 6

"The synopsis of the rule."
const SYNOPSIS = "Global non-const variables should have type annotations"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> is_global_decl(n) && !is_constant(n) && !isnothing(n.parent) && is_mod_toplevel(n.parent), node -> begin
        _check(this, ctxt, node)
    end)
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, glob_var::SyntaxNode)::Nothing
    # This must not be a [const], so it must be [global].
    @assert is_global_decl(glob_var) "Expected a global declaration, got [$(kind(glob_var))]."
    @assert !is_constant(glob_var) "Run this check on non-const global declarations only!"
    if !haschildren(glob_var)
        @debug "Global declaration has no children, skipping check." glob_var
        return nothing
    end
    if kind(glob_var) == K"global" glob_var = first_child(glob_var) end
    if kind(glob_var) == K"="      glob_var = first_child(glob_var) end
    if kind(glob_var) != K"::"
        report_violation(ctxt, this, glob_var,
            "Global non-const variable '$glob_var' does not have a type annotation."
            )
    end
    return nothing
end

end # module GlobalNonConstVariablesShouldHaveTypeAnnotations
