module DoNotCreateGlobalVariablesInFunctions

using ...GlobalVariableHelpers: created_globals

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "do-not-create-global-variables-in-functions"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Create global variables at the module level"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"global", n -> _check(this, ctxt, n))
    return nothing
end

"""
Report each variable that a `global` statement in a function creates, see `created_globals`.
The rule `avoid-global-variables` leaves these variables out, so that a global is reported
by one of the two rules and not by both.
"""
function _check(this::Check, ctxt::AnalysisContext, statement::SyntaxNode)::Nothing
    for name in created_globals(statement)
        report_violation(ctxt, this, name,
            "The global variable '$name' is created in a function: create it at the " *
            "module level, and only change it in the function.")
    end
    return nothing
end

end # module DoNotCreateGlobalVariablesInFunctions
