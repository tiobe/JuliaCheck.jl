module CommentHelpers

using JuliaSyntax: @K_str, @KSet_str, SyntaxNode, kind, child_position_span, view, JuliaSyntax as JS
using ..WhitespaceHelpers: combine_ranges, normalized_green_child_range

export Comment, CommentBlock, get_comments, get_comment_blocks, get_range, get_text, contains_comments

struct Comment
    range::UnitRange
    text::AbstractString
end

"Block of consecutive line comments, with only whitespace in between"
const CommentBlock = Vector{Comment}

"""
Returns true if the node has any direct children that are comments. This does *not* include
docstrings, only inline comments `# Comment` and multiline comments `#= Comment =#`
"""
function contains_comments(sn::SyntaxNode)::Bool
    gn = sn.raw
    return !isnothing(gn.children) && any(n -> kind(n) == K"Comment", gn.children)
end

"The comment that is the green child number `i` of `sn`."
function _comment_at(sn::SyntaxNode, i::Int)::Comment
    range = normalized_green_child_range(sn, i)
    return Comment(range, JS.view(sn.source, range))
end

function get_comments(sn::SyntaxNode)::Vector{Comment}
    is_comment = [kind(ch) == K"Comment" for ch in sn.raw.children]
    return [_comment_at(sn, i) for i in findall(is_comment)]
end

"""
Get the range and text representation of the direct children that are comment nodes.
Subsequent single-line comments are merged. Only sibling comments can ever belong to the same block.
"""
function get_comment_blocks(sn::SyntaxNode)::Vector{CommentBlock}
    # Combine consecutive comment siblings into blocks if there is only whitespace between
    # them: whitespace does not interrupt a block, and any other child does.
    significant = [
        (i, kind(ch)) for (i, ch) in enumerate(sn.raw.children)
        if kind(ch) ∉ KSet"Whitespace NewlineWs"
    ]
    # The number of children that are not comments before each child: the comments that have
    # the same number have none in between, so they are one block.
    before = cumsum([child_kind != K"Comment" for (_, child_kind) in significant])
    comments = [
        (before[n], i) for (n, (i, child_kind)) in enumerate(significant)
        if child_kind == K"Comment"
    ]
    return [
        [_comment_at(sn, i) for (block, i) in comments if block == number]
        for number in unique(first.(comments))
    ]
end

"Get the text from a comment, excluding '#'s"
get_text(comment::Comment)::AbstractString = strip(comment.text, ['#', '='])
get_text(block::CommentBlock)::AbstractString = join(map(get_text, block), "\n")

"Get the byte range spanning the entire comment or block"
get_range(comment::Comment)::UnitRange = comment.range
get_range(block::CommentBlock)::UnitRange = combine_ranges(map(get_range, block))

end # module CommentHelpers
