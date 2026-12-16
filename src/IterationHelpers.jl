module IterationHelpers

using JuliaSyntax: SyntaxNode, children, is_leaf, kind, numchildren, sourcetext
using JuliaSyntax: @K_str

export binding_names
export is_enumerate_call
export is_name_used
export pair_pattern

"The index and the element that a pattern takes apart, or nothing if it does not."
const NullablePair = Union{Tuple{SyntaxNode, SyntaxNode}, Nothing}

"The ways to write the function that pairs each element of a collection with its index."
const ENUMERATE_NAMES = (
    "enumerate",
    "Base.enumerate",
    "Iterators.enumerate",
    "Base.Iterators.enumerate",
)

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

end # module IterationHelpers
