module UseDotMacroForComplicatedBroadcasts

using ...BroadcastHelpers: BroadcastDots, broadcast_dots, is_broadcast_root, needs_dot_macro

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "use-dot-macro-for-complicated-broadcasts"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Use the @. macro for complicated broadcasting"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_broadcast_root, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report the broadcast that `root` is the top of if it should be written with the macro `@.`,
see `needs_dot_macro`. The report is on the whole broadcast, and on the assignment too if
it is one, as `@.` is written before the assignment: `@. y = a * b + c`.
"""
function _check(this::Check, ctxt::AnalysisContext, root::SyntaxNode)::Nothing
    if !needs_dot_macro(root)
        return nothing
    end
    dots = broadcast_dots(root)
    total = dots.operators + dots.functions
    report_violation(ctxt, this, root,
        "This broadcast has $total dots: use the '@.' macro, so that no dot is missed, " *
        "and the expression is easier to read.")
    return nothing
end

end # module UseDotMacroForComplicatedBroadcasts
