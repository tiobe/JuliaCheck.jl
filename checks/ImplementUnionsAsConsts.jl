module ImplementUnionsAsConsts

using ...TypeAliasHelpers: alias_name, is_type_variable, union_value

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "implement-unions-as-consts"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Implement Unions as const"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    known = known_types(ctxt)
    register_syntaxnode_action(ctxt, n -> is_type_variable(n, known), n -> begin
        _check(this, ctxt, n)
    end)
    return nothing
end

"""
Report the `Union{...}` that a variable of a module holds, when the variable is not a
`const`: `MyUnion = Union{Float64, Nothing}`, also with `where` clauses. A union that does
not have a name, as the type of a field or of an argument, is not reported, and neither is
a variable that holds another type: `variables-containing-types-must-be-const` reports
those, and the unions as well.
"""
function _check(this::Check, ctxt::AnalysisContext, assignment::SyntaxNode)::Nothing
    union = union_value(assignment)
    if isnothing(union)
        return nothing
    end
    name = alias_name(assignment)
    if isnothing(name)
        @debug "Type variable without a name, skipping check." assignment
        return nothing
    end
    report_violation(ctxt, this, union,
        "Declare this Union as a const type: the variable '$name' is not a const.")
    return nothing
end

end # module ImplementUnionsAsConsts
