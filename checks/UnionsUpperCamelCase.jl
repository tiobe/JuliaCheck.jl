module UnionsUpperCamelCase

using ...Properties: get_assignee, is_named_union, is_upper_camel_case

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "unions-upper-camel-case"
Analysis.severity(::Check) = 9

"The synopsis of the rule."
const SYNOPSIS = "Unions should be implemented in UpperCamelCase"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_named_union, node -> begin
        identifier, name = get_assignee(node)
        if !is_upper_camel_case(name)
            report_violation(ctxt, this, identifier,
                "Union names such as '$name' should be written in \"UpperCamelCase\".")
        end
    end)
    return nothing
end

end # module UnionsUpperCamelCase
