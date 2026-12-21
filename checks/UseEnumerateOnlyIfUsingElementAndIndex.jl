module UseEnumerateOnlyIfUsingElementAndIndex

using ...IterationHelpers: binding_names, is_enumerate_call, is_name_used, pair_pattern
using JuliaSyntax: sourcetext
using ...SyntaxNodeHelpers: ancestors

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "use-enumerate-only-if-using-element-and-index"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Use enumerate only if the element and its index are used"

"""
Where the pairs of `enumerate` are taken apart: the `pattern`, as `(i, x)`, and the `scope`
in which its names can be used, that is the `for` loop, the generator, the do-block or the
anonymous function that binds them.
"""
struct PairBinding
    pattern::SyntaxNode
    scope::SyntaxNode
end

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(
        ctxt,
        n -> kind(n) in KSet"in do ->",
        n -> _check(this, ctxt, n),
    )
    return nothing
end

"""
Report the pattern that takes apart the pairs of an `enumerate` call, when the index, the
element or both are not used: `for (i, x) in enumerate(names)`, a comprehension or a
generator, `map(enumerate(names)) do (i, x)`, and `map(((i, x),) -> x, enumerate(names))`.

Every other shape is left alone, as the pairs are then not known to be taken apart: a single
variable for the pair, `for pair in enumerate(names)`, or `enumerate` as one of many
iterators, `zip(enumerate(names), values)`.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    for binding in _find_bindings(node)
        parts = pair_pattern(binding.pattern)
        if isnothing(parts)
            continue
        end
        index, element = parts
        index_is_unused = !_is_used(index, binding)
        element_is_unused = !_is_used(element, binding)
        if index_is_unused || element_is_unused
            message = _message(index, element, index_is_unused, element_is_unused)
            report_violation(ctxt, this, binding.pattern, message)
        end
    end
    return nothing
end

"""
The pattern that `node` binds to the pairs of `enumerate`: a list with that one pattern,
or an empty list if `node` does not bind one.
"""
function _find_bindings(node::SyntaxNode)::Vector{PairBinding}
    if kind(node) == K"in"
        return _find_loop_bindings(node)
    end
    # A do-block or an anonymous function is the only one to look at the pairs of the
    # `enumerate` call that is the other argument of the same call. With other arguments
    # it cannot be told which one the function that is called gives to it.
    parent = node.parent
    if isnothing(parent) || kind(parent) != K"call"
        return PairBinding[]
    end
    arguments = _positional_arguments(parent)
    if length(arguments) != 2
        return PairBinding[]
    end
    first_argument, second_argument = arguments
    if kind(node) == K"do"
        enumerate_call, function_argument = first_argument, second_argument
    else
        function_argument, enumerate_call = first_argument, second_argument
    end

    if function_argument !== node || !is_enumerate_call(enumerate_call)
        return PairBinding[]
    end
    pattern = _destructured_parameter(first(children(node)))
    return isnothing(pattern) ? PairBinding[] : [PairBinding(pattern, node)]
end

"""
The arguments of `call` without its keyword arguments, `; init = 0` or `, init = 0`, which
the function that is called does not give to the function that it calls.
"""
function _positional_arguments(call::SyntaxNode)::Vector{SyntaxNode}
    arguments = children(call)[2:end]
    return filter(argument -> !(kind(argument) in KSet"parameters ="), arguments)
end

"The `i, x` of `for (i, x) in enumerate(names)`, in a loop, a comprehension or a generator."
function _find_loop_bindings(spec::SyntaxNode)::Vector{PairBinding}
    if numchildren(spec) != 2 || kind(spec.parent) != K"iteration"
        return PairBinding[]
    end
    pattern, iterable = children(spec)
    if !is_enumerate_call(iterable)
        return PairBinding[]
    end
    # A loop, a comprehension and a generator bind their variables for all of their parts:
    # the body, the condition of a filter and the iterations that follow.
    enclosing = ancestors(spec)
    scope_index = findfirst(n -> kind(n) in KSet"for generator", enclosing)
    return isnothing(scope_index) ? PairBinding[] :
        [PairBinding(pattern, enclosing[scope_index])]
end

"""
The `(i, x)` of the one parameter `((i, x),)` of an anonymous function or a do-block, which
takes the pair apart, or `nothing` for any other list of parameters. The pair `(i, x)` is
not the same as the parameters `i, x`: those are two parameters, for a function called with
two arguments.
"""
function _destructured_parameter(parameters::SyntaxNode)::Analysis.NullableSyntaxNode
    if kind(parameters) != K"tuple" || numchildren(parameters) != 1
        return nothing
    end
    return first(children(parameters))
end

"Whether any of the names of `part`, the index or the element, is used in the scope."
function _is_used(part::SyntaxNode, binding::PairBinding)::Bool
    return any(
        name -> is_name_used(name, binding.scope, binding.pattern),
        binding_names(part),
    )
end

function _message(
    index::SyntaxNode,
    element::SyntaxNode,
    index_is_unused::Bool,
    element_is_unused::Bool,
)::String
    index_text, element_text = strip(sourcetext(index)), strip(sourcetext(element))
    if index_is_unused && element_is_unused
        return "Neither the index '$index_text' nor the element '$element_text' is " *
            "used, so enumerate() is not needed"
    elseif index_is_unused
        return "The index '$index_text' is not used: iterate over the collection " *
            "itself, without enumerate()"
    end
    return "The element '$element_text' is not used: iterate over the indices of the " *
        "collection, with eachindex(), or with 1:length() if it has no indices, and " *
        "not over enumerate()"
end

end # module UseEnumerateOnlyIfUsingElementAndIndex
