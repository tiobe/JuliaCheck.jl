module SyntaxNodeHelpers

using JuliaSyntax: SyntaxNode, GreenNode, kind, numchildren, children, source_location, is_operator,
    is_infix_op_call, is_prefix_op_call, byte_range, is_leaf
using JuliaSyntax: first_byte, last_byte, source_line
import JuliaSyntax: @K_str, @KSet_str
using ..Properties: is_boolean_operator, is_function_call

export ancestors, is_scope_construct, is_in_global_scope, apply_to_operands, extract_special_value, find_node_at_position
export calls_function, chained_operators, infix_operands, is_chain_head, leftmost_operand
export unwrap_statement, spans_lines
export SpecialValue

const AnyTree = Union{SyntaxNode, GreenNode}

"The children of an infix operator call: the left operand, the operator, the right operand."
const INFIX_CALL_CHILDREN = 3

"The children of `a && b` and `a || b`: the left and the right operand, as the operator is a token."
const BOOLEAN_OPERATOR_CHILDREN = 2

"Returns list of ancestors for given node, excluding self, ordered by increasing distance."
function ancestors(node::SyntaxNode; include_self::Bool=false)::Vector{SyntaxNode}
    list = Vector{SyntaxNode}()
    if include_self
        push!(list, node)
    end
    n = node.parent
    while !isnothing(n)
        push!(list, n)
        n = n.parent
    end
    return list
end

"Applies function to operands of given operator node."
function apply_to_operands(node::SyntaxNode, func::Function)::Nothing
    if numchildren(node) != 3
        @debug "Skipping comparison with a number of children != 3 at $(source_location(node))" node
    elseif is_infix_op_call(node)
        lhs, _, rhs = children(node)
        func(lhs)
        func(rhs)
    elseif is_prefix_op_call(node)
        _, op = children(node)
        func(op)
    end
    return nothing
end

"""
The operators that form the chain headed by `node`: `node` itself and, recursively, the
operators among its operands, as long as they satisfy `is_chained`. The result is empty if
`node` does not satisfy `is_chained`.

For `a |> f |> g`, which is parsed as `(a |> f) |> g`, a test for `|>` gives both operators.
An operand that is not a chained operator ends the chain: in `f(a |> g) |> h` the inner `|>`
is part of the call, and forms a chain of its own. Parentheses are not part of the syntax
tree, so `a |> (f |> g)` is one chain as well.
"""
function chained_operators(node::SyntaxNode, is_chained::Function)::Vector{SyntaxNode}
    if !is_chained(node)
        return SyntaxNode[]
    end
    nested = [chained_operators(operand, is_chained) for operand in infix_operands(node)]
    return reduce(vcat, nested; init=[node])
end

"""
The operands of an infix operator expression, `[lhs, rhs]`. That is an infix operator call
like `a + b` or `a |> f`, or one of the short-circuit operators `a && b` and `a || b`.
It is empty for any other node.
"""
function infix_operands(node::SyntaxNode)::Vector{SyntaxNode}
    if is_infix_op_call(node) && numchildren(node) == INFIX_CALL_CHILDREN
        lhs, _, rhs = children(node)
        return [lhs, rhs]
    elseif is_boolean_operator(node) && numchildren(node) == BOOLEAN_OPERATOR_CHILDREN
        lhs, rhs = children(node)
        return [lhs, rhs]
    end
    return SyntaxNode[]
end

"Whether `node` is the operator that heads its chain: it is not an operand of another one."
function is_chain_head(node::SyntaxNode, is_chained::Function)::Bool
    return is_chained(node) && (isnothing(node.parent) || !is_chained(node.parent))
end

"""
Whether the code of `node` calls a function, in `node` itself or anywhere inside it:
`f(a)`, `!f(a)`, `x > f(a)`, `v[f(a)]` and `"\$(f(a))"` do, and `a + b` and `!a` do not, as
operators are not functions here (see `is_function_call`).

The code that `node` only defines or builds is not looked into, as it is not run where it
is written: an anonymous function (`x -> f(x)`), quoted code (`:(f(x))`), and the arguments
of a macro call (`@info f(x)`), which a macro may use in any way.
"""
function calls_function(node::SyntaxNode)::Bool
    if is_function_call(node)
        return true
    elseif is_leaf(node) || kind(node) in KSet"-> function quote macrocall"
        return false
    end
    return any(calls_function, children(node))
end

"The first operand of the chain headed by `node`, that is, of its leftmost operator."
function leftmost_operand(node::SyntaxNode, is_chained::Function)::SyntaxNode
    while is_chained(node)
        node = first(children(node))
    end
    return node
end

"""
Return the construct that `statement` is made of, looking through a docstring, macro calls,
and the call of a `do` block. That is the `function` in a documented `@inline function ...`,
the `do` node in `foreach(items) do item ... end`, and `x` in `@show x`: a macro call is
looked through to its last argument. Any other statement is returned as it is.
"""
function unwrap_statement(statement::SyntaxNode)::SyntaxNode
    node = statement
    while numchildren(node) > 0 && kind(node) in KSet"doc macrocall"
        node = children(node)[end]
    end

    if kind(node) == K"call" && numchildren(node) > 0 && kind(children(node)[end]) == K"do"
        return children(node)[end]
    end
    return node
end

"Whether the code of `node` is on more than one line."
function spans_lines(node::SyntaxNode)::Bool
    first_line = source_line(node.source, first_byte(node))
    last_line = source_line(node.source, last_byte(node))
    return first_line < last_line
end

""" Identifiers representing Infinity. """
const INF_VALUES = Set(["Inf", "Inf16", "Inf32", "Inf64"])

""" Identifiers representing Not-a-Number floating point values. """
const NAN_VALUES = Set(["NaN", "NaN16", "NaN32", "NaN64"])

""" Identifiers representing Missing values. """
const MISSING_VALUES = Set(["missing", "Missing"])

""" Identifiers representing Nothing values. """
const NOTHING_VALUES = Set(["nothing", "Nothing"])

""" Set of all special values. """
const SPECIAL_VALUES = union(INF_VALUES, NAN_VALUES, MISSING_VALUES, NOTHING_VALUES)

"""
Extract special value from given expression.
Special values are `Inf`, `NaN`, `nothing`, `missing`, and variants (Inf16, NaN64, etc).

Example input -> output:
    ```
    Base.Inf32 -> Inf32
    Inf64 -> Inf64
    ````

See https://docs.julialang.org/en/v1/manual/integers-and-floating-point-numbers/#Special-floating-point-values
"""
function extract_special_value(expr::SyntaxNode)::Union{String, Nothing}
    sign = ""
    if kind(expr) == K"call" && numchildren(expr) > 1
        first, second = children(expr)[1:2]
        if kind(first) == K"Identifier" && string(first) ∈ ("-", "+")
            expr = second
        end
    end

    if kind(expr) == K"." && length(children(expr)) >= 2
        # For qualified names like Base.Inf, return just the Inf part
        expr = last(children(expr))
    end

    if kind(expr) == K"Identifier"
        value = string(expr)
        if value ∈ SPECIAL_VALUES
            return value
        end
    end

    return nothing
end

"""
Return a list of all descendant nodes of the given node that match the predicate.
By default visits the full tree. Use `stop_traversal=true` to stop recursing into subtree when a node matches predicate.
"""
function find_descendants(pred::Function, node::AnyTree, stop_traversal::Bool=false)::Vector{AnyTree}
    out = Vector{AnyTree}()
    if pred(node)
        push!(out, node)
        if stop_traversal
            return out
        end
    end
    if !is_leaf(node)
        for child in children(node)
            append!(out, find_descendants(pred, child, stop_traversal))
        end
    end
    return out
end

"""
Finds deepest node containing the given `pos`.
If there is no `SyntaxNode` that contains the position, the `toplevel` node is returned.
"""
function find_node_at_position(node::SyntaxNode, pos::Integer)::NullableSyntaxNode
    # Check if the current node contains the position
    if ! (pos in byte_range(node))
        return nothing
    end

    # Search through children to find the most specific node
    for child in something(children(node), [])
        found_child = find_node_at_position(child, pos)
        if !isnothing(found_child)
            return found_child
        end
    end

    # If no child matches, this is the most specific node
    return node
end

"""
Return a list of `Identifier` SyntaxNodes representing all assignees of the given assignment node.

Examples:
* `a::Int64, b::String, c = someFunc()` returns `[a, b, c]`
* `c, d = someFunc()` returns `[c, d]`
* `a.x, b[1], c = someFunc()` returns `[c]`: a field and an element are not assignees, and
  neither is a name that is used to reach them.
* `A{T<:Real} = Vector{T}` returns `[A]`: what is in the braces are its parameters.
"""
function get_all_assignees(node::SyntaxNode)::Vector{SyntaxNode}
    @assert kind(node) == K"=" "Expected a [=] node, got [$(kind(node))]."
    return _assigned_names(first(children(node)))
end

"The nodes of the names that the left-hand side `target` of an assignment gives a value to."
function _assigned_names(target::SyntaxNode)::Vector{SyntaxNode}
    if kind(target) == K"Identifier"
        return [target]
    elseif kind(target) in KSet". ref" || is_leaf(target)
        return SyntaxNode[]
    elseif kind(target) in KSet":: curly where"
        # What comes after the first child is a type or a parameter, and not a name.
        return _assigned_names(first(children(target)))
    end
    return mapreduce(_assigned_names, vcat, children(target); init=SyntaxNode[])
end

"""
The names of the fields that the left-hand side `lhs` of an assignment gives a value to.

Examples, where the left-hand side is the part before the `=`:
* `point.x = 1` returns `["x"]`.
* `point.x::Int, line.slope, total = 1, 2, 3` returns `["x", "slope"]`: `total` is a variable.
* `point.x, line.rest... = 1, 2, 3` returns `["x", "rest"]`: a splat assigns the field too.
* `point.:x = 1` and `point.var"x" = 1` return `["x"]`: they are the same field as `point.x`.
  `var"..."` is the way to write a name that is not an identifier, so `point.var"odd name" = 1`
  returns `["odd name"]`.
* `point.coordinates[1] = 1` returns `[]` and `point.origin.x = 1` returns `["x"]`: they change
  the contents of a field (`coordinates`, `origin`), not the field itself.
* `point.:(x + 1) = 1` returns `[]`: the name is computed, so it is not known.
"""
function get_assigned_field_names(lhs::SyntaxNode)::Vector{String}
    if kind(lhs) == K"." && numchildren(lhs) > 0
        name = last(children(lhs))
        # `point.:x` and `point.var"x"` wrap the identifier in a `quote` or a `var` node.
        if kind(name) in KSet"quote var" && numchildren(name) == 1
            name = first(children(name))
        end
        return kind(name) == K"Identifier" ? [string(name)] : String[]
    elseif kind(lhs) == K"tuple"
        return mapreduce(get_assigned_field_names, vcat, children(lhs); init=String[])
    elseif kind(lhs) in KSet":: ..."
        return get_assigned_field_names(first(children(lhs)))
    end
    return String[]
end

"""
Whether this node introduces a new scope.
See https://docs.julialang.org/en/v1/manual/variables-and-scoping/
"""
function is_scope_construct(node::SyntaxNode)::Bool
    return kind(node) in KSet"module baremodule struct for while try macro function"
end

"""
Whether this node is in global scope: it is part of a module body (or of a file), and no
construct that could open a local scope sits between the node and that module.

Only `begin` blocks, `if` and `elseif` statements, the ternary operator, the boolean
operators `&&` and `||`, `const` declarations and docstrings are known to leave the scope
alone, as are the module (`module` and `baremodule`) and file
(`toplevel`) levels themselves. Any other ancestor is assumed to open a scope, which includes loops,
`let`, `try`, functions, lambdas and macro calls. Macro calls are on that list because many
macros (like `@testset`) wrap their body in a scope. When in doubt the answer is `false`.
"""
function is_in_global_scope(node::SyntaxNode)::Bool
    return all(ancestors(node)) do ancestor
        kind(ancestor) in KSet"block if elseif ? && || const doc module toplevel"
    end
end

end # module SyntaxNodeHelpers
