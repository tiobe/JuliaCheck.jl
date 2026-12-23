module VariablesContainingTypesMustBeConst

using ...TypeAliasHelpers: alias_name, is_type_variable

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "variables-containing-types-must-be-const"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Implement variables that contain types as consts"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    known = known_types(ctxt)
    register_syntaxnode_action(ctxt, n -> is_type_variable(n, known), n -> begin
        _check(this, ctxt, n)
    end)
    return nothing
end

"""
Report the name of a variable that holds a type, a union or a parameterized type, and is not
a `const`. The names that are not a variable are left alone, see `is_type_variable`.
"""
function _check(this::Check, ctxt::AnalysisContext, assignment::SyntaxNode)::Nothing
    name = alias_name(assignment)
    if isnothing(name)
        @debug "Type variable without a name, skipping check." assignment
        return nothing
    end
    report_violation(ctxt, this, name,
        "Variable '$name' holds a type, so it must be a const: const $name = ...")
    return nothing
end

end # module VariablesContainingTypesMustBeConst
