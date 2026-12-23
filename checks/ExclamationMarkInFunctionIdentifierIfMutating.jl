module ExclamationMarkInFunctionIdentifierIfMutating

using JuliaSyntax: SyntaxNode, children
using ...MutatingFunctionsHelpers: get_mutated_variables_in_scope
using ...Properties: get_func_body, get_func_name, get_string_fn_args, is_function

include("_common.jl")
struct Check <: Analysis.AbstractCheck end

Analysis.id(::Check) = "exclamation-mark-in-function-identifier-if-mutating"
Analysis.severity(::Check) = 4
Analysis.synopsis(::Check) =
    "Only functions postfixed with an exclamation mark can mutate an argument"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(
        ctxt, _is_nonmutating_fn, n -> _check_function(this, ctxt, n)
    )
    return nothing
end

function _is_nonmutating_fn(n::SyntaxNode)::Bool
    if !is_function(n)
        return false
    end
    name = get_func_name(n)
    # A method of a callable object, `(f::Foo)(x)`, has no name to add a `!` to.
    return !isnothing(name) && !endswith(string(name), "!")
end

function _check_function(
    this::Check, ctxt::AnalysisContext, function_node::SyntaxNode
)::Nothing
    body = get_func_body(function_node)
    if isnothing(body)
        # A function stub (`function f end`) has no body, so it cannot mutate anything.
        return nothing
    end
    func_arg_strings = get_string_fn_args(function_node)
    all_mutated_variables = get_mutated_variables_in_scope(body)
    for func_arg in func_arg_strings
        if func_arg in all_mutated_variables
            report_violation(ctxt, this, function_node,
                "Function mutates argument $(string(func_arg)) without having an " *
                "exclamation mark.")
        end
    end
    return nothing
end

end # end ExclamationMarkInFunctionIdentifierIfMutating
