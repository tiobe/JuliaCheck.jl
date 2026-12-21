module DoNotTypeAnnotateValues

import JuliaSyntax: sourcetext

using ...Properties: get_parameter_nodes, is_anonymous_function, is_function, is_macro

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "do-not-type-annotate-values"
Analysis.severity(::Check) = 2

"The synopsis of the rule."
const SYNOPSIS = "Do not type annotate values"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(
        ctxt,
        n -> is_function(n) || is_macro(n) || is_anonymous_function(n),
        n -> _check(this, ctxt, n),
    )
    return nothing
end

"""
Report the parameters of a function, a macro or an anonymous function whose default value
has a type annotation, while the parameter has none. That is `f(x = 1::Int)`, and not
`f(x::Int = 1)`.
"""
function _check(this::Check, ctxt::AnalysisContext, function_node::SyntaxNode)::Nothing
    for argument in get_parameter_nodes(function_node)
        if _has_annotated_default(argument)
            parameter, annotated_value = children(argument)
            name = sourcetext(parameter)
            type = sourcetext(last(children(annotated_value)))
            report_violation(
                ctxt,
                this,
                annotated_value,
                "The type annotation applies to the default value, not to parameter " *
                "'$name'; write '$name::$type = ...'",
            )
        end
    end
    return nothing
end

"""
Whether `argument` is `name = value::Type`, where `name` has no annotation.
A prefix `::Type` is not an annotation of a value, as it has no value: it has one child.
"""
function _has_annotated_default(argument::SyntaxNode)::Bool
    if kind(argument) != K"=" || numchildren(argument) != 2
        return false
    end
    parameter, default = children(argument)
    is_annotated_value = kind(default) == K"::" && numchildren(default) == 2
    return is_annotated_value && kind(parameter) != K"::"
end

end # module DoNotTypeAnnotateValues
