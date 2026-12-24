module FunctionsMutateOnlyZeroOrOneArguments

using JuliaSyntax: SyntaxNode, children, kind, @K_str
using ...MutatingFunctionsHelpers: get_mutated_variables_in_scope,
    overwrites_second_argument
using ...Properties: get_flattened_fn_arg_nodes, get_func_arguments, get_func_body,
    get_func_name, get_string_arg, is_function

include("_common.jl")
struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "functions-mutate-only-zero-or-one-arguments"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Functions should change only one or zero argument(s)"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_function, n -> _check_function(this, ctxt, n))
    return nothing
end

function _check_function(
    this::Check, ctxt::AnalysisContext, function_node::SyntaxNode
)::Nothing
    body = get_func_body(function_node)
    if isnothing(body)
        # A function stub (`function f end`) has no body, so it cannot mutate anything.
        return nothing
    end
    func_arg_nodes = get_flattened_fn_arg_nodes(function_node)
    all_mutated_variables = get_mutated_variables_in_scope(body)
    # A method of `lmul!` or `ldiv!` changes its second argument, and cannot choose another.
    # juliacheck: ignore avoid-hard-coded-numbers -- the position of an argument
    first_checked = _is_method_that_overwrites_second(function_node) ? 3 : 2
    for func_arg in func_arg_nodes[first_checked:end]
        func_arg_string = get_string_arg(func_arg)
        if func_arg_string in all_mutated_variables
            report_violation(ctxt, this, func_arg,
                "Function mutates variable $(string(func_arg_string)) while it is not " *
                "the first argument.")
        end
    end
    return nothing
end

function _is_method_that_overwrites_second(function_node::SyntaxNode)::Bool
    name = get_func_name(function_node)
    if isnothing(name)
        return false
    end
    arguments = get_func_arguments(function_node)
    positional = count(argument -> kind(argument) != K"parameters", arguments)
    return overwrites_second_argument(string(name), positional)
end

end # end FunctionsMutateOnlyZeroOrOneArguments
