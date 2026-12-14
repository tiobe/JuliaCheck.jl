module StructMembersAreInLowerSnakeCase

include("_common.jl")

using ...Properties: get_field_name, get_struct_fields, is_lower_snake, is_struct

struct Check<:Analysis.Check end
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

function _check(this::Check, ctxt::AnalysisContext, field::SyntaxNode)::Nothing
    field_name = get_field_name(field)
    if !isnothing(field_name) && !is_lower_snake(string(field_name))
        report_violation(ctxt, this, field_name, "Field '$field_name' not in \"lower_snake_case\"")
    end
    return nothing
end

end # module StructMembersAreInLowerSnakeCase
