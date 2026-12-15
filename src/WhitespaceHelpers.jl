module WhitespaceHelpers

using JuliaSyntax: SourceFile, SyntaxNode, GreenNode, child_position_span, children,
    is_leaf, kind, byte_range, sourcetext, span, @KSet_str

export followed_by_comment, difference, normalize_range, combine_ranges, find_whitespace_range, get_line_range,
    range_without_leading_whitespace, follows_comma
export operator_token_range, infix_operator_range, green_child_ranges

"A byte range in the source code, or `nothing` if there is none."
const NullableRange = Union{UnitRange{Int}, Nothing}

"""
Find the range of whitespace starting from `start_idx` and going either forward or backward.
"""
function find_whitespace_range(
    text::AbstractString,
    start_idx::Int;
    forward::Bool=true
)::UnitRange{Int}
    find = forward ? nextind : prevind
    first_find = find(text, start_idx)
    i = first_find
    last_find = nothing

    while checkbounds(Bool, text, i) && isspace(text[i])
        last_find = i
        i = find(text, i)
    end

    if isnothing(first_find) || isnothing(last_find)
        return range(first_find; length=0)
    elseif forward
        return first_find:last_find
    else # backward
        return last_find:first_find
    end
    return range(; start=1, length=0) # should not happen
end

"""
Whether the character just before the byte `index` is a comma.

JuliaSyntax puts the whitespace before an operand, a line break included, in the range of
that operand when it follows a comma, as in the `<:V` of `Dict{<:K, <:V}`. A rule about the
whitespace around an operator uses this to leave that whitespace to the rules about commas.
"""
function follows_comma(code::AbstractString, index::Int)::Bool
    return index > firstindex(code) && code[prevind(code, index)] == ','
end

"""
Returns true if the range in source is followed by a comment (inline comment)
This is used e.g. to exclude comment indents from whitespace checks.
"""
function followed_by_comment(range::UnitRange, source::SourceFile)::Bool
    fixedrange = char_range(source, range)
    next_char =
        fixedrange.stop < lastindex(source.code) ? source.code[fixedrange.stop+1] : ' '
    return next_char == '#'
end

"""
Convert byte range to character range in given source file.
"""
function char_range(source::SourceFile, byte_range::UnitRange{Int})::UnitRange{Int}
    if length(byte_range) == 0
        return range(thisind(source, byte_range.start); length=0)
    end
    return thisind(source, byte_range.start):thisind(source, byte_range.stop)
end

"""
Calculate the result of subtracting a set of ranges from `base_range`.

Example: difference(1:20, [3:6, 10:15, 20:25]) = [1:2, 7:9, 16:19].
"""
function difference(
    one::UnitRange{Int},
    others::Vector{UnitRange{Int}}
)::Vector{UnitRange{Int}}
    result = [one]
    for other in others
        new_result = Vector{UnitRange{Int}}()
        for r in result
            append!(new_result, _difference(r, other))
        end
        result = new_result
    end
    return result
end

"""
Calculate the result of subtracting a range from `base_range`.

Example: difference(1:20, 10:15) = [1:9, 16:20].
"""
function _difference(one::UnitRange{Int}, other::UnitRange{Int})::Vector{UnitRange{Int}}
    if isempty(one) || isempty(other) || one.stop < other.start || other.stop < one.start
        return [one]
    end
    if other.start <= one.start
        return [(other.stop + 1):(one.stop)]
    elseif other.stop >= one.stop
        return [(one.start):(other.start - 1)]
    else
        return [(one.start):(other.start - 1), (other.stop + 1):(one.stop)]
    end
    return []
end

"""
Get the absolute byte range in the source file for the given relative range to the SyntaxNode.
"""
function normalize_range(base_node::SyntaxNode, relative_range::UnitRange)::UnitRange{Int}
    start = relative_range.start + base_node.position - 1
    stop = relative_range.stop + base_node.position - 1
    return start:stop
end

"""
Get the byte range of `node` without the whitespace at its start.

JuliaSyntax lets the range of some nodes start with the whitespace before them, for example
that of `global X = 1` in `const global X = 1`, which starts at the space after `const`.
"""
function range_without_leading_whitespace(node::SyntaxNode)::UnitRange{Int}
    node_range = byte_range(node)
    text = sourcetext(node)
    leading_bytes = ncodeunits(text) - ncodeunits(lstrip(text))
    return (node_range.start + leading_bytes):node_range.stop
end

"""
Get the normalized range of the GreenNode at descendant path `path` from the GreenNode corresponding to SyntaxNode `sn`

See `JuliaSyntax.child_position_span(::GreenNode, ::Int..)`
"""
function normalized_green_child_range(sn::SyntaxNode, path::Int...)::UnitRange{Int}
    _, p, span = child_position_span(sn.raw, path...)
    range = p:p + span - 1
    return normalize_range(sn, range)
end

"""
Get the byte range of the operator of a node like `a && b`, `a || b` or `a = b`.

In these nodes the operator is not a child node, but a token of the underlying green tree,
of the same kind as the node itself, next to the operands. Whitespace, parentheses and
comments around it do not matter. Returns `nothing` if the node has no such token.
"""
function operator_token_range(node::SyntaxNode)::NullableRange
    green_children = something(children(node.raw), GreenNode[])
    index = findfirst(c -> is_leaf(c) && kind(c) == kind(node), green_children)
    return isnothing(index) ? nothing : normalized_green_child_range(node, index)
end

"""
Get the byte range of the operator of an infix node like `a <: b`: the token between the two
operands. Unlike `operator_token_range` this needs no token of the node's own kind, which an
infix `<:` does not have: its token is an identifier. Whitespace, parentheses and comments
around it do not matter. Returns `nothing` if the node is not such an infix node.
"""
function infix_operator_range(node::SyntaxNode)::NullableRange
    green_children = something(children(node.raw), GreenNode[])
    parts = findall(c -> kind(c) ∉ KSet"Whitespace NewlineWs Comment", green_children)
    if length(parts) != 3 || !is_leaf(green_children[parts[2]])
        return nothing
    end
    return normalized_green_child_range(node, parts[2])
end

"""
Get the byte ranges of the direct children of `node` in the green tree that are nodes
(not tokens) and satisfy `is_wanted`, in source order. Whitespace, newlines and comments
before the code of a child are not part of its range.

The syntax tree has no parentheses, but the green tree has: an operand between parentheses
is a child of kind `parens`, so it is a different child than the operand inside. That makes
this the way to tell `(a && b) || c` from `a && b || c`.
"""
function green_child_ranges(node::SyntaxNode, is_wanted::Function)::Vector{UnitRange{Int}}
    green_children = something(children(node.raw), GreenNode[])
    wanted = findall(c -> !is_leaf(c) && is_wanted(c), green_children)
    ranges = [normalized_green_child_range(node, index) for index in wanted]
    return [
        (first(r) + _leading_trivia_length(green_children[i])):last(r)
        for (i, r) in zip(wanted, ranges)
    ]
end

"""
The length in bytes of the whitespace, newlines and comments at the start of a green node.
A node that is the last operand of an operator, like the `b && c` in `a || b && c`, owns
the trivia between the operator and its first token. When that token is the start of a
node of its own, like the call `x > 1` in `a || x > 1 && c`, the trivia is inside that node.
"""
function _leading_trivia_length(green::GreenNode)::Int
    trivia_length = 0
    for child in something(children(green), GreenNode[])
        if is_leaf(child) && kind(child) ∈ KSet"Whitespace NewlineWs Comment"
            trivia_length += span(child)
        else
            return trivia_length + (is_leaf(child) ? 0 : _leading_trivia_length(child))
        end
    end
    return trivia_length
end

"""
Combine several ranges into one continuous range spanning across all of them.
Gaps and overlap are ignored.

Example: combine_ranges([2:14, 7:19, 25:30]) = 2:30
"""
function combine_ranges(ranges::Vector{UnitRange{Int}})::UnitRange{Int}
    if isempty(ranges)
        return 1:0
    end
    nonempty_ranges = filter(r -> !isempty(r), ranges)
    s = minimum((r -> r.start).(nonempty_ranges))
    e = maximum((r -> r.stop).(nonempty_ranges))
    return s:e
end

"""
Get the byte range spanning the line at the given line number in the source file.
"""
function get_line_range(line_nr::Int, source::SourceFile)::Union{UnitRange{Int}, Nothing}
    if !checkbounds(Bool, source.line_starts, line_nr)
        return nothing
    end
    start_byte = source.line_starts[line_nr]
    end_byte = line_nr == lastindex(source.line_starts) ? lastindex(source.code) : source.line_starts[line_nr+1] - 1
    return start_byte:end_byte
end

end # module WhitespaceHelpers
