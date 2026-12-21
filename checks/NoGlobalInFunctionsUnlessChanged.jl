module NoGlobalInFunctionsUnlessChanged

using ...GlobalVariableHelpers: unneeded_globals

include("_common.jl")

struct Check <: Analysis.Check end
Analysis.id(::Check) = "no-global-in-functions-unless-changed"
Analysis.severity(::Check) = 3

function Analysis.synopsis(::Check)::String
    return "Use the global keyword only in functions changing a global, non-const variable"
end

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"global", n -> _check(this, ctxt, n))
    return nothing
end

"""
Report each variable that a `global` statement in a function declares and that the function
does not assign, see `unneeded_globals`. The rule `avoid-global-variables` leaves these
variables out, so that a global is reported by one of the rules and not by both.
"""
function _check(this::Check, ctxt::AnalysisContext, statement::SyntaxNode)::Nothing
    for name in unneeded_globals(statement)
        report_violation(ctxt, this, name,
            "The global variable '$name' is declared in a function that does not assign " *
            "it: remove the declaration, as reading it or changing what it holds does " *
            "not need the `global` keyword.")
    end
    return nothing
end

end # module NoGlobalInFunctionsUnlessChanged
