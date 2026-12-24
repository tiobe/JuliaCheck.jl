module IndentationHelpers

using JuliaSyntax: SourceFile, source_location, GreenNode, children, span, kind, head,
    has_flags, PARENS_FLAG, @KSet_str, @K_str
using ..LineHelpers: is_blank_line

export comment_line_numbers
export ends_line
export indentation_length
export indentation_width
export is_lined_up
export line_indentation
export starts_line
export starts_statement
export visual_column

"""
The number of columns of one level of indentation, as in
`indentation-levels-are-four-spaces`.
"""
const INDENT_WIDTH = 4

"""
The number of columns that a tab counts for in the indentation rules: one level of
indentation, so that a tab is reported by `use-spaces-instead-of-tabs` and not also as a
wrong indentation.
"""
const TAB_WIDTH = INDENT_WIDTH

"""
The width in columns of the whitespace at the start of `text`: a space counts for one column
and a tab for `TAB_WIDTH`. Only spaces and tabs count, so a line break ends the indentation.
"""
function indentation_width(text::AbstractString)::Int
    width = 0
    for char in text
        if char == ' '
            width += 1
        elseif char == '\t'
            width += TAB_WIDTH
        else
            break
        end
    end
    return width
end

"""
The number of characters at the start of `text` that `indentation_width` counts: its leading
spaces and tabs. They take one byte each, so this is also the length of the indentation in
bytes, as a byte range of the source code needs it.
"""
function indentation_length(text::AbstractString)::Int
    stop = findfirst(!_is_blank, text)
    return isnothing(stop) ? ncodeunits(text) : stop - 1
end

"""
The width in columns of the indentation of line `line_nr` of `source`, see
`indentation_width`. A line that holds only whitespace has the width of that whitespace.
"""
function line_indentation(source::SourceFile, line_nr::Int)::Int
    first_byte = source.line_starts[line_nr]
    return indentation_width(SubString(source.code, first_byte))
end

"""
The column, counting from 1, of the character that starts at byte `byte` of `source`, where
a tab counts for `TAB_WIDTH` columns wherever it is, as in `indentation_width`, and any
other character for one. It is a flat width, not the column that an editor shows: a tab
does not go on to the next tab stop, so after code a tab can take fewer columns than
`TAB_WIDTH` in the editor, and two comments that look aligned there can be in other
columns here. `source_location` counts a tab for one column, so a comment that follows
code that is indented with tabs is in another column than it looks.
"""
function visual_column(source::SourceFile, byte::Int)::Int
    line_nr = source_location(source, byte)[1]
    first_byte = source.line_starts[line_nr]
    column = 1
    for char in SubString(source.code, first_byte, prevind(source.code, byte))
        column += char == '\t' ? TAB_WIDTH : 1
    end
    return column
end

"The keywords that can start a line of their own, inside the statement that they belong to."
const KEYWORDS_OF_A_LINE = KSet"end else elseif catch finally"

"""
Whether the code or comment at byte `byte` of the tree `root`, the first one of its line,
starts a statement of a block, or is a keyword like `end` or `else`. It is `false` on a line
that continues a statement, like the second line of a list of arguments or of a condition. A
comment counts when it is between the statements of a block.
"""
function starts_statement(root::GreenNode, byte::Int)::Bool
    node = root
    start = 1
    starts = true
    in_let = false
    while !isnothing(children(node)) && !isempty(children(node))
        parts = children(node)
        index = 1
        while start + span(parts[index]) <= byte
            start += span(parts[index])
            index += 1
        end

        if _is_statement_list(node, in_let)
            starts = true
        else
            starts = starts && all(_is_trivia, view(parts, 1:(index - 1)))
        end

        # The first block of a `let` holds its bindings, which are not statements.
        in_let = kind(node) == K"let" && index == findfirst(c -> kind(c) == K"block", parts)
        node = parts[index]
    end

    return starts || kind(node) in KEYWORDS_OF_A_LINE
end

"""
Whether the line that starts with the code or comment at byte `byte` of `source`, whose tree
is `root`, is lined up with code on an earlier line. A keyword like `end` or `else` is lined
up at the column of the keyword that opened its block, like the `if` of an `if` block. Any
other line has to continue a statement, and be lined up with the code that it continues:

- with the first item after the innermost bracket that is open there, or with the first one
  after a `;` in those brackets;
- as a closing bracket, with the bracket that it closes;
- with the start of an expression that began on an earlier line, inside those brackets, like
  the `a` of `return a ||`;
- with the first name of an `export`, `public`, `using` or `import` list;
- with `any_item`, with any item of those brackets that is on the line of the bracket.
"""
function is_lined_up(
    source::SourceFile, root::GreenNode, byte::Int; any_item::Bool
)::Bool
    column = visual_column(source, byte)
    is_at_column(other::Int) = visual_column(source, other) == column
    opener = _block_opener(root, byte)
    if !isnothing(opener)
        return is_at_column(opener)
    elseif starts_statement(root, byte)
        return false
    end
    path = _path_in_statement(root, byte)
    bracketed, opening = _innermost_bracket(path, byte)

    if !isnothing(opening) && source.code[byte] in ")]}"
        return is_at_column(opening)
    end

    anchors = _list_starts(source, path)
    if !isnothing(opening)
        bracket_node = path[bracketed]
        append!(anchors, _item_starts(source, bracket_node..., byte))
        if any_item
            line = source_location(source, opening)[1]
            items = _items(bracket_node..., byte)
            append!(
                anchors, filter(item -> source_location(source, item)[1] == line, items)
            )
        end
    end
    line_start = source.line_starts[source_location(source, byte)[1]]
    for (node, start) in view(path, (bracketed + 1):length(path))
        first_byte = _first_code_byte(node, start)
        if first_byte < line_start
            push!(anchors, first_byte)
        end
    end

    return any(is_at_column, anchors)
end

"""
The byte of the keyword that opened the block of the keyword at byte `byte`, as the `if` of
an `else` or `end`, or the `try` of a `catch`. It is `nothing` if there is no keyword like
`end` at `byte`.
"""
function _block_opener(root::GreenNode, byte::Int)::Union{Int, Nothing}
    path = Tuple{GreenNode, Int}[(root, 1)]
    node = root
    start = 1
    while !isnothing(children(node)) && !isempty(children(node))
        parts = children(node)
        index = 1
        while start + span(parts[index]) <= byte
            start += span(parts[index])
            index += 1
        end
        node = parts[index]
        push!(path, (node, start))
    end

    if length(path) == 1 || !(kind(node) in KEYWORDS_OF_A_LINE)
        return nothing
    end

    # An `elseif` and a `catch` are nodes of their own, inside the `if` or `try`.
    index = length(path) - 1
    while kind(first(path[index])) in KSet"elseif else catch finally"
        index -= 1
    end
    return _first_code_byte(path[index]...)
end

"""
The nodes that hold byte `byte`, with the byte where each of them starts, from the statement
of the innermost list of statements down to the token at `byte`.
"""
function _path_in_statement(root::GreenNode, byte::Int)::Vector{Tuple{GreenNode, Int}}
    path = Tuple{GreenNode, Int}[]
    node = root
    start = 1
    in_let = false
    while !isnothing(children(node)) && !isempty(children(node))
        parts = children(node)
        index = 1
        while start + span(parts[index]) <= byte
            start += span(parts[index])
            index += 1
        end

        if _is_statement_list(node, in_let)
            empty!(path)
        end

        in_let = kind(node) == K"let" && index == findfirst(c -> kind(c) == K"block", parts)
        node = parts[index]
        push!(path, (node, start))
    end
    return path
end

"""
The index in `path` of the innermost node with a bracket that opens before byte `byte`, and
the byte of that bracket. They are 0 and `nothing` if there is none.
"""
function _innermost_bracket(
    path::Vector{Tuple{GreenNode, Int}}, byte::Int
)::Tuple{Int, Union{Int, Nothing}}
    for index in reverse(eachindex(path))
        node, start = path[index]
        for part in something(children(node), GreenNode[])
            if start >= byte
                break
            elseif kind(part) in KSet"( [ {" && isnothing(children(part))
                return (index, start)
            end
            start += span(part)
        end
    end
    return (0, nothing)
end

"""
The bytes where a list in the brackets of `node` starts, before byte `byte`: that of the
first item after the opening bracket, and after each `;`, if it is on the same line.
"""
function _item_starts(
    source::SourceFile, node::GreenNode, start::Int, byte::Int
)::Vector{Int}
    starts = Int[]
    for part in something(children(node), GreenNode[])
        if start >= byte
            break
        end

        is_opening = kind(part) in KSet"( [ {" && isnothing(children(part))
        if is_opening || kind(part) == K"parameters"
            # The bracket, or the `;` that the parameters start with.
            mark = is_opening ? start : _first_code_byte(part, start)
            item = findnext(!_is_blank, source.code, nextind(source.code, mark))
            if !isnothing(item) && !(source.code[item] in "\r\n#")
                push!(starts, item)
            end
        end
        start += span(part)
    end
    return starts
end

"The bytes where the items in the brackets of `node` start, before byte `byte`."
function _items(node::GreenNode, start::Int, byte::Int)::Vector{Int}
    items = Int[]
    opened = kind(node) == K"parameters"
    for part in something(children(node), GreenNode[])
        if start >= byte
            break
        end

        if kind(part) in KSet"( [ {" && isnothing(children(part))
            opened = true
        elseif kind(part) == K"parameters"
            append!(items, _items(part, start, byte))
        elseif opened && !_is_trivia(part) && !(kind(part) in KSet") ] } , ;")
            push!(items, _first_code_byte(part, start))
        end
        start += span(part)
    end
    return items
end

"""
The bytes where the names of an `export`, `public`, `using` or `import` statement start:
that of the first one, and of the first one after a `:`. `path` holds the nodes of the
statement, see `_path_in_statement`.
"""
function _list_starts(source::SourceFile, path::Vector{Tuple{GreenNode, Int}})::Vector{Int}
    starts = Int[]
    for (node, start) in path
        if kind(node) in KSet"export public using import"
            _add_name_starts!(starts, source, node, start)
        end
    end
    return starts
end

"Add to `starts` the byte of the name after each keyword or `:` in `node`."
function _add_name_starts!(
    starts::Vector{Int}, source::SourceFile, node::GreenNode, start::Int
)::Nothing
    for part in something(children(node), GreenNode[])
        is_token = isnothing(children(part))
        if is_token && kind(part) in KSet"export public using import :"
            after = start + span(part)
            name = findnext(!_is_blank, source.code, after)
            if !isnothing(name) && !(source.code[name] in "\r\n#")
                push!(starts, name)
            end
        elseif !is_token
            _add_name_starts!(starts, source, part, start)
        end
        start += span(part)
    end
    return nothing
end

"The byte where the code of `node`, which starts at byte `start`, begins: after its trivia."
function _first_code_byte(node::GreenNode, start::Int)::Int
    for part in something(children(node), GreenNode[])
        if !_is_trivia(part)
            return _first_code_byte(part, start)
        end
        start += span(part)
    end
    return start
end

"Whether the children of `node` are statements. `bindings`: they are those of a `let`."
function _is_statement_list(node::GreenNode, bindings::Bool)::Bool
    if kind(node) == K"block"
        # `(a; b)` is a `block` between parentheses, and not a list of statements on lines.
        return !bindings && !has_flags(head(node), PARENS_FLAG)
    end
    return kind(node) in KSet"toplevel doc"
end

_is_trivia(node::GreenNode)::Bool = kind(node) in KSet"Whitespace NewlineWs Comment"

"Whether `char` is a space or a tab: the whitespace that indentation is made of."
_is_blank(char::AbstractChar)::Bool = char == ' ' || char == '\t'

"""
Whether the byte `byte` of `source` is the first thing on its line: there is nothing but
spaces and tabs between the start of the line and `byte`.
"""
function starts_line(source::SourceFile, byte::Int)::Bool
    line_nr = source_location(source, byte)[1]
    first_byte = source.line_starts[line_nr]
    return all(_is_blank, SubString(source.code, first_byte, prevind(source.code, byte)))
end

"""
Whether the byte `last_byte` of `source` is the last thing on its line: there is nothing but
spaces and tabs between it and the end of the line. `last_byte` is the last byte of a
character, as the end of the range of a token is.
"""
function ends_line(source::SourceFile, last_byte::Int)::Bool
    code = source.code
    index = nextind(code, last_byte)
    while index <= ncodeunits(code)
        char = code[index]
        if char == '\n' || char == '\r'
            return true
        elseif !_is_blank(char)
            return false
        end
        index = nextind(code, index)
    end
    return true
end

"""
The numbers of the lines that a comment takes up, in `source`, as given by its byte `range`:
the line where it starts, and each of the lines that follow it up to the one where it ends,
except for the lines that are empty or hold only whitespace. A comment with `#` is on one
line; a comment between `#=` and `=#` can span several.
"""
function comment_line_numbers(source::SourceFile, range::UnitRange{Int})::Vector{Int}
    first_line = source_location(source, first(range))[1]
    # The end of a range is the last byte of a character, which may be in the middle of it.
    last_line = source_location(source, thisind(source.code, last(range)))[1]
    # The first and the last line hold the start and the end of the comment, which are not
    # whitespace, so only the lines in between can be blank.
    return [
        line_nr for line_nr in first_line:last_line
        if line_nr == first_line || line_nr == last_line || !is_blank_line(source, line_nr)
    ]
end

end # module IndentationHelpers
