module ExclamationMarkInFunctionIdentifierIfMutating

using JuliaSyntax: SyntaxNode, children, is_dotted
using ...MutatingFunctionsHelpers: get_mutated_variables_in_scope
using ...Properties: get_func_body, get_func_name, get_string_fn_args, is_function

include("_common.jl")
struct Check<:Analysis.Check end

Analysis.id(::Check) = "exclamation-mark-in-function-identifier-if-mutating"
Analysis.severity(::Check) = 4
function Analysis.synopsis(::Check)::String
    return "Only functions postfixed with an exclamation mark can mutate an argument"
end

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, _is_nonmutating_fn, n -> _check_function(this, ctxt, n))
    return nothing
end

function _is_nonmutating_fn(n::SyntaxNode)::Bool
    return is_function(n) && !endswith(string(get_func_name(n)), "!")
end

function _check_function(this::Check, ctxt::AnalysisContext, function_node::SyntaxNode)::Nothing
    body = get_func_body(function_node)
    if isnothing(body)
        # A function stub (`function f end`) has no body, so it cannot mutate anything.
        return nothing
    end
    func_arg_strings = get_string_fn_args(function_node)
    all_mutated_variables = get_mutated_variables_in_scope(ctxt, body)
    for func_arg in func_arg_strings
        if func_arg ∈ all_mutated_variables
            report_violation(ctxt, this, function_node,
                "Function mutates argument $(string(func_arg)) without having an exclamation mark.")
        end
    end
    return nothing
end

end # end ExclamationMarkInFunctionIdentifierIfMutating
