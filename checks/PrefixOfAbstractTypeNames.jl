module PrefixOfAbstractTypeNames

using ...Properties: find_lhs_of_kind

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "prefix-of-abstract-type-names"
Analysis.severity(::Check) = 4
Analysis.synopsis(::Check) = "Abstract type names should be prefixed by \"Abstract\""

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(
        ctxt, n -> kind(n) == K"abstract", node -> _check(this, ctxt, node)
    )
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    type_id = find_lhs_of_kind(K"Identifier", node)
    if isnothing(type_id)
        @debug "Type declaration without a name, skipping check." node
        return nothing
    end
    type_name = string(type_id)
    if ! startswith(type_name, "Abstract")
        report_violation(ctxt, this, type_id,
            "Abstract type names like $type_name should have prefix \"Abstract\"."
            )
    end
    return nothing
end

end # module PrefixOfAbstractTypeNames
