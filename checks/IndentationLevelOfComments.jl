module IndentationLevelOfComments

using JuliaSyntax: SourceFile, byte_range
using ...IndentationHelpers: line_indentation, visual_column, starts_line, ends_line,
    comment_line_numbers
using ...LineHelpers: trimmed_line_range
using ...Properties: is_root_node

include("_common.jl")

"""
The keywords that end a block or a part of it. A comment after code that ends with one of
them labels the end of the block wherever the line starts, see `_labels_closer`.
"""
const BLOCK_KEYWORDS = KSet"end else elseif catch finally"

"""
The tokens that close a block or a bracket, or that continue a block after its body: the
`BLOCK_KEYWORDS` and the closing brackets. A line that starts with one of them is indented
like the code that opened the block, one level less than the body that comes before it. A
comment in front of it may belong to that body, or to the line itself, see
`_accepted_indentations`.
"""
const CLOSERS = (BLOCK_KEYWORDS..., KSet") ] }"...)

"The default of the option `body_indentation`: four columns, as in the other rules."
const DEFAULT_BODY_INDENTATION = 4

"The tokens that hold no code: whitespace, line breaks with the indentation, and comments."
const TRIVIA = KSet"Whitespace NewlineWs Comment"

"""
The check has one option, `body_indentation`: the width in columns by which the body of a
block is indented relative to the code that opens it, which is where a comment goes in a
block that holds nothing else. It is the width of one level of indentation of the code,
so it is to be set for code that is not indented by four spaces, as in
`Check(body_indentation=2)`, or from the command line with
`--option indentation-level-of-comments:body_indentation=2`, or with `--enable` and the
same setting, which checks only this rule.
"""
struct Check <: Analysis.Check
    body_indentation::Int

    function Check(; body_indentation::Int=DEFAULT_BODY_INDENTATION)
        if body_indentation < 1
            throw(ArgumentError("body_indentation must be 1 or more: $body_indentation"))
        end
        return new(body_indentation)
    end
end
Analysis.id(::Check) = "indentation-level-of-comments"
Analysis.severity(::Check) = 9
Analysis.options(::Type{Check}) = (body_indentation=Int,)
Analysis.synopsis(::Check) = "Indent comments like the surrounding code"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report the lines that hold nothing but a comment, or a part of a comment between `#=` and
`=#`, and that are not indented like the code around them, see `_accepted_indentations`.
A comment after code on the same line, or one that is followed by code on the line where it
ends, is not about the layout of a line of its own and is left alone. So is a comment that
goes on under such a comment, see `_continues_trailing_comment`, unless that comment labels
a closer, as in `end # module Foo` or `x = 1; end # done`. A construct that is complete on
its line, as in `abstract type Foo end # a`, labels nothing.
The violation covers the text of the line, without its indentation, which is empty for a
comment that is not indented at all.
"""
function _check(this::Check, ctxt::AnalysisContext, root::SyntaxNode)::Nothing
    source = root.source
    leaves = ctxt.greenleaves
    for (i, leaf) in enumerate(leaves)
        if kind(leaf) != K"Comment"
            continue
        end
        if !(starts_line(source, first(leaf.range)) && ends_line(source, last(leaf.range)))
            continue
        end
        if _continues_trailing_comment(root, leaves, i)
            continue
        end
        accepted = _accepted_indentations(this, source, leaves, i)
        for line_nr in comment_line_numbers(source, leaf.range)
            found = line_indentation(source, line_nr)
            if found ∉ accepted
                report_violation(ctxt, this, trimmed_line_range(source, line_nr),
                    _message(found, accepted))
            end
        end
    end
    return nothing
end

"""
Whether the comment `leaves[i]`, which is on a line of its own, goes on with the comment
that ends the line before it: that line holds code followed by a comment, or is itself such
a continuation, and the comment starts in the same column, where a tab counts for four
columns as it does in the indentation. A comment that takes several lines after code is
written like that, aligned under its first line, and it is not indented like code.

A comment that labels a closer is not the start of such a comment, see `_labels_closer`.
After `end # module Foo` the `#` is where a level of indentation ends, as `end` and a space
take four columns, so the comment under it is in the column of any other indented comment,
and it is checked like one. After `x = 1; end # done` the `#` is in any column, but the
comment labels the end of the block as well, and what is under it is not a continuation.
This is so when the block starts on an earlier line. A construct that is complete on its
line, as in `abstract type Foo end # a` or `if a return end # b`, has no end to label, and
the comment under its comment goes on with it like with any other code.
"""
function _continues_trailing_comment(
    root::SyntaxNode, leaves::Vector{GreenLeaf}, i::Int
)::Bool
    source = root.source
    column = visual_column(source, first(leaves[i].range))
    while i > 2
        # A line break with the indentation of the comment, and the comment before it.
        line_break, previous = leaves[i - 1], leaves[i - 2]
        if kind(line_break) != K"NewlineWs" || kind(previous) != K"Comment"
            return false
        end
        if visual_column(source, first(previous.range)) != column
            return false
        end
        if !starts_line(source, first(previous.range))
            return !_labels_closer(root, leaves, i - 2)
        end
        i -= 2
    end
    return false
end

"""
Whether the comment `leaves[comment_index]`, which follows code, labels a closer: the first
leaf of the line that holds code is one of `CLOSERS`, as in `end # module Foo`, or the last
leaf of code before the comment ends a block that starts on an earlier line, as in
`x = 1; end # done`, see `_ends_block_of_earlier_line`. A bracket that is the last code of
a line that starts with something else ends a call or a collection, and the comment after
it goes on with code like any other: `foo(1) # a`.
"""
function _labels_closer(
    root::SyntaxNode, leaves::Vector{GreenLeaf}, comment_index::Int
)::Bool
    source = root.source
    line = _line_of(source, first(leaves[comment_index].range))
    first_code = nothing
    last_code = nothing
    index = comment_index - 1
    # The leaves that end on the line, back to the line break. A string that takes several
    # lines and ends on this line is a leaf that is not a closer, and it ends the walk. A
    # leaf that has no text is not code: the placeholder that is put between `catch` and a
    # comment is one, and `catch # trailing` is a closer with a comment all the same.
    while index >= 1
        leaf = leaves[index]
        if !isempty(leaf.range)
            if _line_of(source, last(leaf.range)) != line
                break
            end
            if kind(leaf) ∉ TRIVIA
                first_code = index
                if isnothing(last_code)
                    last_code = index
                end
            end
        end
        index -= 1
    end
    if isnothing(first_code)
        return false
    end
    return kind(leaves[first_code]) ∈ CLOSERS ||
        _ends_block_of_earlier_line(root, leaves[last_code], line)
end

"""
Whether `leaf`, the last code on the line `line`, is a keyword of `BLOCK_KEYWORDS` that ends
a block, or a part of it, that starts on an earlier line.

`else`, `elseif`, `catch` and `finally` are followed by the rest of the block on the next
lines, which is a block that goes on. An `end` closes a construct, which is the most
specific node that has the `end` in its range, as the keyword is not a node of its own. If
the construct starts on the same line, as in `abstract type Foo end` or `if a return end`,
it is complete on the line and the `end` labels nothing. If the node is not found, or does
not end with the `end`, the answer is no: the rule says nothing when it is not sure.
"""
function _ends_block_of_earlier_line(root::SyntaxNode, leaf::GreenLeaf, line::Int)::Bool
    if kind(leaf) ∉ BLOCK_KEYWORDS
        return false
    end
    if kind(leaf) != K"end"
        return true
    end
    construct = find_syntaxnode_at_position(root, first(leaf.range))
    if isnothing(construct) || last(byte_range(construct)) != last(leaf.range)
        return false
    end
    return _line_of(root.source, first(byte_range(construct))) < line
end

"""
The widths of indentation that the comment `leaves[i]` may have, in ascending order.

The comment belongs to the code that follows it, so it is indented like the first line after
it that holds code. If that line starts with a closer, the comment may also be at the end
of the body that the closer ends, which is indented like the last line of code before the
comment or, if the last line of code is part of a longer statement or the body holds
nothing but comments, one level deeper than the closer, as the option `body_indentation`
says. A comment with no code after it, at the end of a file, may be at the start of the
line, or indented like the code before it.
"""
function _accepted_indentations(
    this::Check, source::SourceFile, leaves::Vector{GreenLeaf}, i::Int
)::Vector{Int}
    next_index = findnext(leaf -> kind(leaf) ∉ TRIVIA, leaves, i + 1)
    at_closer = !isnothing(next_index) && kind(leaves[next_index]) ∈ CLOSERS
    if isnothing(next_index)
        like_next = [0]
    else
        next_indentation =
            line_indentation(source, _line_of(source, first(leaves[next_index].range)))
        closer_indentation = next_indentation + this.body_indentation
        like_next = at_closer ? [next_indentation, closer_indentation] : [next_indentation]
    end
    like_previous = Int[]
    if isnothing(next_index) || at_closer
        previous_index = findprev(leaf -> kind(leaf) ∉ TRIVIA, leaves, i - 1)
        if !isnothing(previous_index)
            last_byte = last(leaves[previous_index].range)
            like_previous = [line_indentation(source, _line_of(source, last_byte))]
        end
    end
    return sort!(unique!(vcat(like_next, like_previous)))
end

"The number of the line of `source` where the character that has the byte `byte` is."
function _line_of(source::SourceFile, byte::Int)::Int
    # The end of a range is the last byte of a character, which may be in the middle of it.
    return source_location(source, thisind(source.code, byte))[1]
end

function _message(found::Int, accepted::Vector{Int})::String
    columns = found == 1 ? "1 column" : "$found columns"
    return "Comment is indented $columns instead of $(join(accepted, " or "))."
end

end # module IndentationLevelOfComments
