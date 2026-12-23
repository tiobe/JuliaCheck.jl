module TooComplicatedListComprehension

using ...IterationHelpers: loop_variables

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "too-complicated-list-comprehension"
Analysis.severity(::Check) = 5
Analysis.synopsis(::Check) = "Use another loop for this complicated list comprehension"

"The most variables that the loops of a list comprehension may bind."
const MAX_LOOP_VARIABLES = 2

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(
        ctxt,
        n -> kind(n) in KSet"comprehension typed_comprehension",
        n -> _check(this, ctxt, n),
    )
    return nothing
end

"""
Report a list comprehension, `[... for ...]` and `T[... for ...]`, that has more than
`MAX_LOOP_VARIABLES` loop variables, counting the ones of every `for` and of a pattern that
takes a tuple apart: `[w * p * d for (w, p, d) in zip(ws, ps, ds)]` has three.

Only the number of variables counts, not the length of the comprehension or what it does.
A generator that is not in brackets, `sum(x for x in xs)`, is not a list comprehension.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    variables = loop_variables(node)
    found = length(variables)
    if found > MAX_LOOP_VARIABLES
        quoted = ["'$name'" for name in variables]
        names = join(quoted, ", ")
        report_violation(ctxt, this, node,
            "This list comprehension has $found loop variables ($names), " *
            "but the limit is $MAX_LOOP_VARIABLES.")
    end
    return nothing
end

end # module TooComplicatedListComprehension
