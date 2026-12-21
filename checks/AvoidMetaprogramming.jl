module AvoidMetaprogramming

using ...MetaprogrammingHelpers: eval_function_callee, eval_macro_range
using ...MetaprogrammingHelpers: macro_definition_name, metaprogramming_construct

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "avoid-metaprogramming"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Reading and writing macros is tricky. Avoid writing macros"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    # Every node is given to `_check`, which finds what it is once: a predicate that does
    # the same would do the work again for each node that is reported.
    register_syntaxnode_action(ctxt, _ -> true, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report the metaprogramming that `node` is, on the name that makes it so: the name of a
macro that is defined, `eval` or `@eval`. A node that is none is left alone. The call of
any other macro, like `@enum`, is not reported.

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
