module StructMembersAreInLowerSnakeCase

using ...Properties: get_field_name, get_struct_fields, is_lower_snake, is_struct

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "struct-members-are-in-lower-snake-case"
Analysis.severity(::Check) = 8
Analysis.synopsis(::Check) = "Struct members should be in \"lower_snake_case\""

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_struct, node -> begin
        for field in get_struct_fields(node)
            _check(this, ctxt, field)
        end
    end)
    return nothing
end

"""
Report the name of a field, given its declaration as returned by `get_struct_fields`, if
it is not in lower_snake_case.

Examples, with the declaration as source text:
* `NominalPosition::Float64` is reported, and `nominal_position::Float64` is not.
* The name is found whatever surrounds it: `const HireDate::Int`, `@atomic VisitCount::Int`,
  `RetryLimit::Int = 3` (with `@kwdef`) and `"The badge number." BadgeNumber::Int` (with a
  docstring) are reported.
* `var"OddName"::Int` is reported as `OddName`: `var"..."` writes a name that is not an
  identifier.
* A declaration without a name, such as a lone macro call, is not reported.
"""
function _check(this::Check, ctxt::AnalysisContext, field::SyntaxNode)::Nothing
    field_name = get_field_name(field)
    if !isnothing(field_name) && !is_lower_snake(string(field_name))
        report_violation(ctxt, this, field_name,
            "Field '$field_name' not in \"lower_snake_case\"")
    end
    return nothing
end

end # module StructMembersAreInLowerSnakeCase
