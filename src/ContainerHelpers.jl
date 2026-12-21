module ContainerHelpers

using JuliaSyntax: SyntaxNode, children, kind, numchildren, @K_str, @KSet_str
using ..Properties: is_broadcasting
using ..TypeAliasHelpers: BASE_TYPE_NAMES

export container_with_contents

"A name, or nothing."
const NullableString = Union{String, Nothing}

"A kind of container, or nothing."
const NullableKind = Union{Symbol, Nothing}

"The constructors of a dictionary that take the entries as arguments."
const DICTIONARY_CONSTRUCTORS = ("Dict", "IdDict", "OrderedDict", "LittleDict")

"The constructors of a set that take the elements as arguments."
const SET_CONSTRUCTORS = ("Set", "OrderedSet", "IdSet")

"""
The kind of container that the expression `node` creates, when it is one that can be changed
and is given elements: `:array`, `:dictionary` or `:set`. It is `nothing` for anything else,
also when it is not known what the code creates.

- An array is a literal with elements, `[1, 2]`, or a literal with the type of its elements,
  `String["a", "b"]`. A matrix, `[1 2; 3 4]`, a comprehension and an empty array are not.
- A dictionary or a set is the call of one of its constructors with something to fill it
  with, `Dict("a" => 1)` and `Set([1, 2])`, with or without type parameters.
  `Dict{String, Int}()` is empty, and so it is not.
- A chained assignment has the container of its last value: `const A = B = [1, 2]` gives
  `A` and `B` the same array. A broadcast, `B .= [1, 2]` and `@. B = [1, 2]`, changes an
  array that is there.
- A `Ref`, a lock and a call of any other function are not containers that this recognizes.
"""
function container_with_contents(node::SyntaxNode)::NullableKind
    if kind(node) == K"vect"
        return _has_elements(children(node)) ? :array : nothing
    elseif kind(node) == K"ref"
        return _is_array_with_type(node) ? :array : nothing
    elseif kind(node) == K"call"
        return _constructed_container(node)
    elseif kind(node) == K"=" && !is_broadcasting(node) && numchildren(node) == 2
        return container_with_contents(last(children(node)))
    end
    return nothing
end

"Whether `nodes` has a node that is not a splat, which can be empty."
function _has_elements(nodes::Vector{SyntaxNode})::Bool
    return any(node -> kind(node) != K"...", nodes)
end

"""
Whether the `ref` `node` is an array written with the type of its elements, with elements.
A type with parameters, as in `Vector{Int}[[1]]`, cannot be indexed, and is always an array.
The name of a type in front of the brackets is also one that can be indexed, `table[1]`, so
only the names of `BASE_TYPE_NAMES` are known, and not a type that the program defines.
"""
function _is_array_with_type(node::SyntaxNode)::Bool
    nodes = children(node)
    type_node = first(nodes)
    elements = nodes[2:end]
    is_type = kind(type_node) == K"curly" ||
        (kind(type_node) == K"Identifier" && string(type_node) in BASE_TYPE_NAMES)
    return is_type && _has_elements(elements)
end

"The container that the call `node` creates, with elements, or `nothing`."
function _constructed_container(node::SyntaxNode)::NullableKind
    nodes = children(node)
    name = _constructor_name(first(nodes))
    if !any(_has_contents, nodes[2:end])
        return nothing
    elseif name in DICTIONARY_CONSTRUCTORS
        return :dictionary
    elseif name in SET_CONSTRUCTORS
        return :set
    end
    return nothing
end

"""
The name of the constructor in the callee of a call: `Dict` in `Dict(...)`,
`Dict{String, Int}(...)` and `Base.Dict(...)`, or `nothing` for anything else.
"""
function _constructor_name(callee::SyntaxNode)::NullableString
    if kind(callee) == K"curly"
        callee = first(children(callee))
    end

    if kind(callee) == K"." && numchildren(callee) == 2
        callee = last(children(callee))
    end
    return kind(callee) == K"Identifier" ? string(callee) : nothing
end

"""
Whether the argument `node` of a constructor can fill the container. It cannot if it is
empty: an empty array, `[]` and `String[]`, an empty tuple, or a list of keyword arguments
with none. A splat can be empty too, as in `Set(xs...)`, `Dict(; options...)` and
`Dict([pairs...])`, so only what is not a splat counts, as in `[xs...]`.
"""
function _has_contents(node::SyntaxNode)::Bool
    if kind(node) == K"..."
        return false
    elseif kind(node) in KSet"vect tuple parameters"
        return _has_elements(children(node))
    elseif kind(node) == K"ref"
        return _has_elements(children(node)[2:end])
    end
    return true
end

end # module ContainerHelpers
