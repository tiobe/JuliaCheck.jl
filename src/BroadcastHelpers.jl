module BroadcastHelpers

using JuliaSyntax: SyntaxNode, children, is_dotted, is_infix_op_call, is_leaf
using JuliaSyntax: is_postfix_op_call, is_prefix_op_call, kind, numchildren
using JuliaSyntax: @K_str, @KSet_str
using ..Properties: inside, is_assignment, is_dot_macro_call

export broadcast_dots
export BroadcastDots
export is_broadcast_root
export needs_dot_macro

"""
How many broadcast dots there are in a broadcast: the dots of the operators, as in
`a .+ b`, `.-a` and `a .&& b`, and the dots of the calls of a function, as in `sin.(a)`.
"""
struct BroadcastDots
    operators::Int
    functions::Int
end

"""
The least number of dots in a broadcast that the macro `@.` should write: with fewer, it is
easy to see all of them, and with as many or more, a dot is easy to miss.
"""
const MIN_DOTS = 3

"""
Whether `node` is a node of a broadcast: a call with a dot, `a .+ b`, `.-a` or `f.(a)`, or
an operator or an assignment with a dot, `a .&& b`, `y .= a` and `y .+= a`.
"""
function _is_broadcast_node(node::SyntaxNode)::Bool
    if is_leaf(node)
        return false
    elseif kind(node) == K"dotcall"
        return true
    end
    return is_dotted(node) && kind(node) in KSet"&& || = op="
end

"""
Whether `node` is the node at the top of a broadcast: it has a dot, and it is not an operand
of another node that has one. The operands of `a .* b .+ c` are `a .* b` and `c`, so the
broadcast is the one that `.+` is the top of. An assignment can be the top, as in
`y .= a .* b .+ c`, and a call or an operator that is not a broadcast, as in `sum(a .* b)`,
is the end of a broadcast.
"""
function is_broadcast_root(node::SyntaxNode)::Bool
    if !_is_broadcast_node(node)
        return false
    end
    return isnothing(node.parent) || !_is_broadcast_node(node.parent)
end

"""
The dots in the broadcast that `root` is the top of, see `is_broadcast_root`. The dot of an
assignment, `.=` and `.+=`, is not counted: it is not one of the dots that are easy to miss
in the expression, and `@.` can keep it, in `@. y = ...`, without changing what is counted.
"""
function broadcast_dots(root::SyntaxNode)::BroadcastDots
    operators = 0
    functions = 0
    if kind(root) in KSet"&& ||"
        operators += 1
    elseif kind(root) == K"dotcall" && _is_operator_call(root)
        operators += 1
    elseif kind(root) == K"dotcall"
        functions += 1
    end

    for child in something(children(root), SyntaxNode[])
        if _is_broadcast_node(child)
            dots = broadcast_dots(child)
            operators += dots.operators
            functions += dots.functions
        end
    end

    return BroadcastDots(operators, functions)
end

"""
Whether the dotted call `node` is written as an operator, `a .+ b` and `.-a`, and not as
the call of a function, `f.(a)`.
"""
function _is_operator_call(node::SyntaxNode)::Bool
    return any(is_operator_form -> is_operator_form(node),
        (is_infix_op_call, is_prefix_op_call, is_postfix_op_call))
end

"""
Whether the broadcast that `root` is the top of should be written with the macro `@.`: it
has `MIN_DOTS` dots or more, at least one of them is the dot of an operator, and `@.` can
write the dots without changing what the code does. That is not so when:
- The broadcast is already in the macro, as the dots are the ones that it is given.
- The code of the broadcast has a call or an operator that has no dot, as in
  `a .* b .+ sum(c)`. The macro would dot `sum` too. It can be left out of the dots with
  `\$`, as in `@. a * b + \$(sum(c))`, but that is a change of the code, and not one of
  the dots.
A chain of calls of functions, `f.(g.(h.(a)))`, has no operator, and is left as it is: the
dots are next to the names, and a dot that is missed is an error and not a slower program.
"""
function needs_dot_macro(root::SyntaxNode)::Bool
    dots = broadcast_dots(root)
    if dots.operators == 0 || dots.operators + dots.functions < MIN_DOTS
        return false
    end
    return !inside(root, is_dot_macro_call) && !_has_undotted_code(root)
end

"""
Whether the code under `node`, `node` included, has what `@.` would dot and has no dot, see
`_needs_dot_from_macro`. What is interpolated with `\$` is not looked at, as the macro
leaves it as it is.
"""
function _has_undotted_code(node::SyntaxNode)::Bool
    if is_leaf(node) || kind(node) == K"$"
        return false
    end
    return _needs_dot_from_macro(node) || any(_has_undotted_code, children(node))
end

"""
Whether the macro `@.` would give `node` a dot, and it has none: a call of a function or an
operator, but a range, `1:n`; an `&&` or an `||`; a chain of comparisons, `a < b < c`; the
tests of a type, `T <: U` and `T >: U`; a juxtaposition, `2x`, which is a product; an
assignment, `x = 1` and `x += 1`; and the call of another macro, which is not known to be
safe.
"""
function _needs_dot_from_macro(node::SyntaxNode)::Bool
    if kind(node) == K"call"
        return !_is_colon_range(node)
    elseif kind(node) in KSet"&& ||"
        return !is_dotted(node)
    elseif kind(node) == K"="
        return !is_dotted(node) && is_assignment(node)
    elseif kind(node) == K"op="
        return !is_dotted(node)
    end
    return kind(node) in KSet"comparison macrocall juxtapose <: >:"
end

"""
Whether `node` is the range `a:b` or `a:s:b`, which `@.` does not dot.

This is not `Properties.is_range`, which is true for the call `range(a, b)` too: `@.` does
dot that call, as it dots every call of a function, and `range.(a, b)` is not a range.
"""
function _is_colon_range(node::SyntaxNode)::Bool
    if !is_infix_op_call(node) || numchildren(node) < 3
        return false
    end
    return string(children(node)[2]) == ":"
end

end # module BroadcastHelpers
