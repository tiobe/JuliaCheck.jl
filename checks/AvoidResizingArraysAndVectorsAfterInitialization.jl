module AvoidResizingArraysAndVectorsAfterInitialization

using JuliaSyntax: children
using ...Properties: is_mutating_call, unqualified_name

include("_common.jl")

"""
An enumeration of all known functions that mutate arrays and vectors.
"""
const ARRAY_MUTATING_CALLS = Set([
    "push!",
    "pushfirst!",
    "pop!",
    "popfirst!",
    "popat!",
    "append!",
    "prepend!",
    "insert!",
    "deleteat!",
    "splice!",
    "empty!",
    "resize!",
    ])

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "avoid-resizing-arrays-and-vectors-after-initialization"
Analysis.severity(::Check) = 8
Analysis.synopsis(::Check) = "Avoid resizing arrays and vectors after initialization"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_mutating_call, n -> _check(this, ctxt, n))
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, call_node::SyntaxNode)::Nothing
    name = unqualified_name(first(children(call_node)))
    if name in ARRAY_MUTATING_CALLS
        report_violation(ctxt, this, call_node, synopsis(this))
    end
    return nothing
end

end # module AvoidResizingArraysAndVectorsAfterInitialization
