module TooManyTypesInUnions

using ...Properties: is_union_decl

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "too-many-types-in-unions"
Analysis.severity(::Check) = 6
Analysis.synopsis(::Check) = "Too many types in Unions"

""" Maximum number of generic arguments in a Union type. """
const MAX_UNION_TYPES = 4

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_union_decl, node -> begin
        local union_types = children(node)[2:end] # discard the 1st, which is "Union"
        local count = length(union_types)
        if count > MAX_UNION_TYPES
            report_violation(ctxt, this, node,
                "Union has too many types ($count > $MAX_UNION_TYPES).")
        end
    end)
    return nothing
end

end # module TooManyTypesInUnions
