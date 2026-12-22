module MetaprogrammingHelpers

using JuliaSyntax: SyntaxNode, byte_range, children, is_leaf, kind, numchildren
using JuliaSyntax: @K_str, @KSet_str
using ..Properties: get_func_name, is_base_name, is_eval_call, is_macro

export eval_function_callee
export eval_macro_range
export macro_definition_name
export metaprogramming_construct

"A node of the syntax tree, or nothing."
const NullableSyntaxNode = Union{SyntaxNode, Nothing}

"A kind of metaprogramming, see `metaprogramming_construct`, or nothing."
const NullableConstruct = Union{Symbol, Nothing}

"""
The node that names the function in the call `node` of `eval`, or `nothing` when `node`
does not call it: `eval(ex)`, `Core.eval(m, ex)` and `Base.eval(m, ex)` are calls of
`eval`, and so are `Base.:eval(m, ex)` and `var"eval"(ex)`, see `is_base_name`.

Not calls of `eval` are:
- The signature of a method, `eval(ex) = Core.eval(Foo, ex)` and
  `function eval(ex) ... end`: it defines the function, which every module does for
  itself, and does not call it. The body of the method is a call.
- `eval` as a value, `map(eval, exprs)`, or as the name of a keyword, `f(; eval = true)`.
- A quoted name that is not after a module, `:eval(ex)`: it calls a symbol.
- The method of an object, `obj.eval(ex)`, and the call of another function,
  `evaluate(ex)`.
"""
function eval_function_callee(node::SyntaxNode)::NullableSyntaxNode
    if kind(node) != K"call" || is_leaf(node)
        return nothing
    end
    callee = first(children(node))
    if !is_base_name(callee, ("eval",)) || _is_signature(node)
        return nothing
    end
    return callee
end

"""
Whether `node` is the signature of a function or a macro: what comes first in the
definition, with its return type and its `where` clause around it.
"""
function _is_signature(node::SyntaxNode)::Bool
    signature = node
    while _is_first_child_of(signature, KSet":: where")
        signature = signature.parent
    end
    return _is_first_child_of(signature, KSet"function macro")
end

"Whether `node` is the first child of a node that is of one of the `kinds`."
function _is_first_child_of(node::SyntaxNode, kinds)::Bool
    parent = node.parent
    if isnothing(parent) || !(kind(parent) in kinds)
        return false
    end
    return first(children(parent)) === node
end

"""
The node to report for the definition of the macro `node`: the one of its name, or the
whole signature when the name cannot be told.
"""
function macro_definition_name(node::SyntaxNode)::SyntaxNode
    @assert is_macro(node) "Expected a [macro] node, got [$(kind(node))]."
    name = get_func_name(node)
    return isnothing(name) ? first(children(node)) : name
end

"""
The bytes of the name of the macro that `node`, a call of `@eval`, calls, with the `@`:
`@eval`, or `Base.@eval` when it is qualified. The range of the name that the syntax tree
has for `@eval` leaves the `@` out, and that of `Base.@eval` does not.
"""
function eval_macro_range(node::SyntaxNode)::UnitRange{Int}
    name = first(children(node))
    range = byte_range(name)
    if kind(name) == K"MacroName"
        return (first(range) - 1):last(range)
    end
    return range
end

"""
The kind of metaprogramming that `node` is, or `nothing` when it is none:
- `:macro` for the definition of a macro, `macro name(args) ... end`. The call of a
  macro, `@enum Color red green`, is not.
- `:eval_macro` for the macro `@eval`, qualified or not.
- `:eval_function` for a call of the function `eval`, see `eval_function_callee`.
"""
function metaprogramming_construct(node::SyntaxNode)::NullableConstruct
    if is_macro(node)
        return :macro
    elseif is_eval_call(node)
        return :eval_macro
    elseif !isnothing(eval_function_callee(node))
        return :eval_function
    end
    return nothing
end

end # module MetaprogrammingHelpers
