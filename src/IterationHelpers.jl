module IterationHelpers

using JuliaSyntax: SyntaxNode, children, is_infix_op_call, is_leaf
using JuliaSyntax: is_prec_assignment, kind, numchildren, sourcetext
using JuliaSyntax: @K_str, @KSet_str
using ..Properties: NullableNode, is_broadcasting
using ..SyntaxNodeHelpers: INFIX_CALL_CHILDREN

export assigns_name
export binding_names
export incremented_name
export integer_assignment
export is_enumerate_call
export is_name_used
export is_variable_read
export iteration_specifications
export loop_variables
export name_mentions
export one_based_range_end
export pair_pattern

"The index and the element that a pattern takes apart, or nothing if it does not."
const NullablePair = Union{Tuple{SyntaxNode, SyntaxNode}, Nothing}

"A name, or nothing."
const NullableSymbol = Union{Symbol, Nothing}

"A name and the integer that it is set to, or nothing."
const NullableIntegerAssignment = Union{Tuple{Symbol, Integer}, Nothing}

"""
The functions that give the indices or the keys of a collection, so a loop over one of them
has the index already. `enumerate` does too, see `is_enumerate_call`.
"""
const INDEX_FUNCTIONS = ("axes", "eachindex", "keys", "pairs")

"The ways to write the function that pairs each element of a collection with its index."
const ENUMERATE_NAMES = (
    "enumerate",
    "Base.enumerate",
    "Iterators.enumerate",
    "Base.Iterators.enumerate",
)

"""
The variable and what it iterates over, for each `var in expr` of a `for` loop: there is more
than one in `for i in 1:3, j in 1:3`. It is empty for any other node.
"""
function iteration_specifications(for_loop::SyntaxNode)::Vector{Tuple{SyntaxNode, SyntaxNode}}
    if kind(for_loop) != K"for" || numchildren(for_loop) == 0 ||
            kind(first(children(for_loop))) != K"iteration"
        return Tuple{SyntaxNode, SyntaxNode}[]
    end
    specs = filter(children(first(children(for_loop)))) do spec
        return kind(spec) == K"in" && numchildren(spec) == 2
    end
    return [(children(spec)[1], children(spec)[2]) for spec in specs]
end

"""
The end of a range that counts from 1 in steps of 1: `length(a)` for `1:length(a)` and for
`range(1, length(a))`, also with the end or the length given as a keyword, as in
`range(1; stop=length(a))`. It is `nothing` for any other node, also for a range that has a
step or does not start at the literal 1.
"""
function one_based_range_end(node::SyntaxNode)::NullableNode
    if kind(node) != K"call" || numchildren(node) < 2
        return nothing
    end
    parts = children(node)
    is_infix = numchildren(node) == INFIX_CALL_CHILDREN && is_infix_op_call(node)
    if is_infix && _is_name(parts[2], :(:))
        return _is_one(parts[1]) ? parts[3] : nothing
    elseif _is_name(parts[1], :range)
        return _end_of_range_call(parts[2:end])
    end
    return nothing
end

"The end of `range(arguments...)`, if it counts from 1 in steps of 1."
function _end_of_range_call(arguments::AbstractVector{SyntaxNode})::NullableNode
    positional = SyntaxNode[]
    keywords = Dict{Symbol, SyntaxNode}()
    for argument in arguments
        # Keywords after a `;` are together in a `parameters` node.
        for part in (kind(argument) == K"parameters" ? children(argument) : [argument])
            if kind(part) == K"=" && kind(first(children(part))) == K"Identifier"
                keywords[first(children(part)).val] = last(children(part))
            elseif kind(part) == K"Identifier" && kind(argument) == K"parameters"
                keywords[part.val] = part # `range(1; length)`
            else
                push!(positional, part)
            end
        end
    end
    # From 1, the length of a range is its end.
    ends = [positional[2:end]; [keywords[k] for k in (:stop, :length) if haskey(keywords, k)]]
    start = isempty(positional) ? get(keywords, :start, nothing) : first(positional)
    is_unit = issubset(keys(keywords), (:start, :stop, :length))
    return !isnothing(start) && _is_one(start) && is_unit && length(ends) == 1 ?
        only(ends) : nothing
end

"""
Whether `node` is a call of `enumerate` with one argument: `enumerate(names)`, and also
`Base.enumerate(names)`, `Iterators.enumerate(names)` and `Base.Iterators.enumerate(names)`.

A call with a splatted argument, `enumerate(arguments...)`, is not, as what it enumerates
is not known. Neither is `names |> enumerate`, or any other function with that name.
"""
function is_enumerate_call(node::SyntaxNode)::Bool
    if kind(node) != K"call" || numchildren(node) != 2
        return false
    end
    callee, argument = children(node)
    return kind(argument) != K"..." && strip(sourcetext(callee)) in ENUMERATE_NAMES
end

"""
Return the index and the element of a pattern that takes a pair apart, as the `(i, x)` of
`for (i, x) in enumerate(names)`, or `nothing` if `node` is not a tuple of exactly two
parts. A part that is splatted, as in `(i, rest...)`, is not accepted either.
"""
function pair_pattern(node::SyntaxNode)::NullablePair
    if kind(node) != K"tuple" || numchildren(node) != 2
        return nothing
    end
    index, element = children(node)
    if kind(index) == K"..." || kind(element) == K"..."
        return nothing
    end
    return (index, element)
end

"""
Return the names that a pattern binds: `i` and `x` for `(i, x)`, and `i`, `a` and `b` for
`(i, (a, b))`.

The type in `x::Int` is not a name, and neither is `_`: nothing can read a value that is
assigned to it. A pattern that binds no name, like `_`, gives an empty list.
"""
function binding_names(pattern::SyntaxNode)::Vector{Symbol}
    if kind(pattern) == K"Identifier"
        return pattern.val == :_ ? Symbol[] : [pattern.val]
    elseif is_leaf(pattern)
        return Symbol[]
    elseif kind(pattern) == K"::"
        # `x::Int` binds `x`, and `::Int` binds nothing.
        has_name = numchildren(pattern) == 2
        return has_name ? binding_names(first(children(pattern))) : Symbol[]
    end
    names = Symbol[]
    for part in children(pattern)
        names = vcat(names, binding_names(part))
    end
    return names
end

"""
Return the names that the iterations of a comprehension or a generator bind, each name once,
in the order of the source: `i`, `j` and `k` for
`[f(i, j, k) for i in a, j in b for k in c]`, and `weight`, `price` and `discount` for
`for (weight, price, discount) in zip(a, b, c)`.

`node` is a `comprehension`, a `typed_comprehension` or a `generator`; any other node gives
an empty list. The iterations of every `for` count, also the ones that have a filter, and
so do the names of a pattern that is inside another one, `(i, (a, b))`. A name of `_` and
the type in `x::Int` are not variables. Neither is a name in a target that is only assigned
to, not declared: `b` and `i` in `for (a, b[i]) in pairs` and `b` and `c` in
`for (a, b.c) in pairs` are read, and `a` is the one variable that is bound.
"""
function loop_variables(node::SyntaxNode)::Vector{Symbol}
    if kind(node) in KSet"comprehension typed_comprehension"
        return loop_variables(last(children(node)))
    elseif kind(node) != K"generator"
        return Symbol[]
    end
    # The first child of a generator is its body; the others are `for` and `if` parts.
    iterations = [
        kind(part) == K"filter" ? first(children(part)) : part
        for part in children(node)[2:end]
    ]
    patterns = [
        first(children(specification))
        for iteration in iterations for specification in children(iteration)
        if numchildren(specification) > 0
    ]
    return unique(reduce(vcat, _bound_names.(patterns); init=Symbol[]))
end

"The kinds of node of a pattern that has names inside that are bound: `(a, b)`, `(; a, b)`."
const PATTERN_KINDS = KSet"tuple parameters ..."

"""
The names that the pattern of a `for` binds, that is, the names that it declares: the
identifiers of a tuple, of a named tuple, of a splat and of `x::Int`, as in `binding_names`.
Unlike it, a node that is not one of these, as the index in `b[i]` and the field in `b.c`,
is a target that is assigned to, and none of its names is bound.
"""
function _bound_names(pattern::SyntaxNode)::Vector{Symbol}
    if kind(pattern) == K"Identifier"
        return pattern.val == :_ ? Symbol[] : [pattern.val]
    elseif kind(pattern) == K"::"
        # `x::Int` binds `x`, and `::Int` binds nothing.
        return numchildren(pattern) == 2 ? _bound_names(first(children(pattern))) : Symbol[]
    elseif kind(pattern) in PATTERN_KINDS
        return reduce(vcat, _bound_names.(children(pattern)); init=Symbol[])
    end
    return Symbol[]
end

"""
Whether an identifier with the given `name` is anywhere in `node`, except inside the
subtree `except`, which is not searched.

This is a search for the name and not a resolution of it, so it is meant to tell that a
name is certainly not used. Every identifier counts as a use, including the name of a
keyword argument, a field (`point.index`), a symbol (`:index`), and a variable of the same
name that is assigned or declared again: the answer can be `true` for a name that is not
the one wanted, and never `false` for a name that is.
"""
function is_name_used(name::Symbol, node::SyntaxNode, except::SyntaxNode)::Bool
    if node === except
        return false
    elseif is_leaf(node)
        return kind(node) == K"Identifier" && node.val == name
    end
    return any(child -> is_name_used(name, child, except), children(node))
end

"""
All the identifiers named `name` in `node`, in the order of the source, except the ones
inside the subtree `except`, which is not searched.

Like `is_name_used`, this is a search for the name. Use `is_variable_read` to tell which of
the identifiers read a variable.
"""
function name_mentions(
    name::Symbol,
    node::SyntaxNode,
    except::SyntaxNode,
)::Vector{SyntaxNode}
    return _mentions(name, node, except)
end

"All the identifiers named `name` in `node`, in the order of the source."
function name_mentions(name::Symbol, node::SyntaxNode)::Vector{SyntaxNode}
    return _mentions(name, node, nothing)
end

function _mentions(name::Symbol, node::SyntaxNode, except)::Vector{SyntaxNode}
    if node === except
        return SyntaxNode[]
    elseif is_leaf(node)
        is_mention = kind(node) == K"Identifier" && node.val == name
        return is_mention ? [node] : SyntaxNode[]
    end
    mentions = SyntaxNode[]
    for child in children(node)
        mentions = vcat(mentions, _mentions(name, child, except))
    end
    return mentions
end

"""
Whether `identifier`, a leaf found by `name_mentions`, reads a variable. It does not when it
is the target of an assignment (`index = 1`, `index += 1`, `index::Int = 1`,
`(index, other) = values`, and also the name of a keyword argument, `f(index = 1)`), the
variable of an iteration (`for index in values`), the field of an object (`point.index`) or
a symbol (`:index`).
"""
function is_variable_read(identifier::SyntaxNode)::Bool
    parent = identifier.parent
    if isnothing(parent)
        return true
    end
    is_field = kind(parent) == K"." && identifier === last(children(parent))
    return !(is_field || kind(parent) == K"quote" || _is_assignment_target(identifier))
end

"""
Whether `node` is what is assigned to, or the variable of an iteration, possibly as a part
of a tuple or with a type: `index` in `index = 1`, `(index, other) = values` and
`index::Int = 1`, but not in `other = (index, 1)`.
"""
function _is_assignment_target(node::SyntaxNode)::Bool
    child, parent = node, node.parent
    while !isnothing(parent)
        if is_prec_assignment(kind(parent)) || kind(parent) == K"in"
            return child === first(children(parent))
        elseif kind(parent) == K"tuple" ||
                (kind(parent) == K"::" && child === first(children(parent)))
            child, parent = parent, parent.parent
        else
            return false
        end
    end
    return false
end

"""
Whether `node` assigns to the variable `name`: `name = value`, `name += value`,
`name::Type = value`, `(name, other) = values`, or `for name in values`. The keyword
argument `f(name = value)` is parsed as an assignment too, and is one here.

A target that is not a name does not assign to a name: `values[name] = 1` does not.
"""
function assigns_name(node::SyntaxNode, name::Symbol)::Bool
    is_assignment = (is_prec_assignment(kind(node)) || kind(node) == K"in")
    if !is_assignment || is_leaf(node)
        return false
    end
    target = first(children(node))
    return kind(target) in KSet"Identifier tuple ::" && name in binding_names(target)
end

"""
The name that the statement `node` increases by one, or `nothing` if it is not an increase.
The forms are `index += 1`, `index = index + 1` and `index = 1 + index`.

A broadcast, `index .+= 1` or `@. index += 1`, is not one, and neither is any other step or
operator.
"""
function incremented_name(node::SyntaxNode)::NullableSymbol
    if kind(node) == K"op=" && !is_broadcasting(node) && numchildren(node) == INFIX_CALL_CHILDREN
        target, operator, step = children(node)
        if kind(target) == K"Identifier" && _is_plus(operator) && _is_one(step)
            return target.val
        end
    elseif kind(node) == K"=" && numchildren(node) == 2
        target, value = children(node)
        if kind(target) == K"Identifier" && _is_sum_with_one(value, target.val)
            return target.val
        end
    end
    return nothing
end

"Whether `node` is `name + 1` or `1 + name`."
function _is_sum_with_one(node::SyntaxNode, name::Symbol)::Bool
    if kind(node) != K"call" || !is_infix_op_call(node) || numchildren(node) != INFIX_CALL_CHILDREN
        return false
    end
    left, operator, right = children(node)
    is_name(n) = kind(n) == K"Identifier" && n.val == name
    is_name_plus_one = is_name(left) && _is_one(right)
    is_one_plus_name = _is_one(left) && is_name(right)
    return _is_plus(operator) && (is_name_plus_one || is_one_plus_name)
end

_is_name(node::SyntaxNode, name::Symbol)::Bool = kind(node) == K"Identifier" && node.val == name
_is_plus(node::SyntaxNode)::Bool = _is_name(node, :+)
_is_one(node::SyntaxNode)::Bool = kind(node) == K"Integer" && node.val == 1

"""
The name and the value of a statement that sets a name to an integer written in decimal,
as in `index = 0` or `index = -1`, or `nothing` for any other statement. A sign written
next to the number is part of the literal: `-1` is one, but `- 1` and `-(1)` are calls. A
name with a type, and a value that is not a literal in decimal, like `0x01` or
`length(values)`, are not accepted.
"""
function integer_assignment(node::SyntaxNode)::NullableIntegerAssignment
    if kind(node) == K"=" && numchildren(node) == 2
        target, value = children(node)
        if kind(target) == K"Identifier" && kind(value) == K"Integer"
            return (target.val, value.val)
        end
    end
    return nothing
end

end # module IterationHelpers
