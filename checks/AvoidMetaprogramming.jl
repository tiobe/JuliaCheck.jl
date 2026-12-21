module AvoidMetaprogramming

using ...MetaprogrammingHelpers: eval_function_callee, eval_macro_range
using ...MetaprogrammingHelpers: macro_definition_name, metaprogramming_construct

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "avoid-metaprogramming"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check)::String =
    "Reading and writing macros is tricky. Avoid writing macros"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, _is_metaprogramming, n -> _check(this, ctxt, n))
    return nothing
end

_is_metaprogramming(node::SyntaxNode)::Bool = !isnothing(metaprogramming_construct(node))

"""
Report the metaprogramming that `node` is, on the name that makes it so: the name of a
macro that is defined, `eval` or `@eval`. The call of any other macro, like `@enum`, is
not reported.

`dfs_traversal` does not go into the code that `@eval` or `quote` hold, so what is only
written there, and not run, is not reported: the macro that makes it is.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    construct = metaprogramming_construct(node)
    if construct == :macro
        name = macro_definition_name(node)
        macro_name = sourcetext(name)
        report_violation(ctxt, this, name,
            "Avoid writing macros: '@$macro_name' generates code, which hides the " *
            "intent and makes the code harder to read and to analyse.")
    elseif construct == :eval_macro
        report_violation(ctxt, this, eval_macro_range(node),
            "Avoid '@eval': code evaluated at run time cannot be pre-compiled, " *
            "and makes the code harder to read and to analyse.")
    elseif construct == :eval_function
        callee = eval_function_callee(node)
        callee_name = sourcetext(callee)
        report_violation(ctxt, this, callee,
            "Avoid '$callee_name': code evaluated at run time cannot be " *
            "pre-compiled, and makes the code harder to read and to analyse.")
    end
    return nothing
end

end # module AvoidMetaprogramming
