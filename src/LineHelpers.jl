module LineHelpers

using JuliaSyntax: SourceFile, source_line_range

export byte_range_from_char
export full_line_range
export is_blank_line
export source_lines
export trimmed_line_range

"""
Return the lines of `source` as a lazy iterator of `(line_nr, text)` tuples, to loop over
with `for (line_nr, text) in source_lines(source)`.

`text` is a view on the source code, without its line terminator (`\\n` or `\\r\\n`), so
`length(text)` is the number of characters a user sees on the line. Because it is a view,
`text.offset` locates it in the source code, which `byte_range_from_char` relies on.

Only `\\n` and `\\r\\n` end a line, as in `JuliaSyntax.SourceFile`; a file using lone `\\r`
as line ending is seen as a single line.
"""
function source_lines(source::SourceFile)::Base.Generator
    code = source.code
    # `SubString(::SubString, ...)` is rooted on the parent string, so if `code` is a view
    # that does not start at the beginning of its parent, `text.offset` would be relative to
    # that parent instead of to `code`. Byte positions in violations are relative to `code`.
    if code isa SubString && code.offset != 0
        code = String(code)
    end
    starts = source.line_starts

    # The last `line_starts` entry is a sentinel past the end, not the start of a line. It
    # equals `ncodeunits(code) + 1`, so `- 1` would land inside a multi-byte last character;
    # `prevind` steps back a whole character instead.
    function line_text(line_nr::Int)::SubString
        next_start = starts[line_nr+1]
        return chomp(SubString(code, starts[line_nr], prevind(code, next_start)))
    end

    return ((line_nr, line_text(line_nr)) for line_nr in 1:length(starts) - 1)
end

"""
Return the byte range in the source code of the part of `line` that starts at character
`char_nr` (counting from 1) and runs to the end of the line.

`line` must come from `source_lines`, and `char_nr` must not exceed `length(line)`.
Characters and bytes differ for non-ASCII text, which is why this conversion exists: byte
ranges are what `report_violation` expects, but rules usually reason in characters.

The range ends on the first byte of the last character, so it is a valid index range of the
source code, as the ranges of the green leaves are: `source.code[range]` is the text.
"""
function byte_range_from_char(line::SubString, char_nr::Int)::UnitRange{Int}
    first_byte = nextind(line, 0, char_nr)
    return (line.offset + first_byte):(line.offset + thisind(line, ncodeunits(line)))
end

"""
Return the byte range of the whole line that has the byte `byte_index`, its line terminator
included.
"""
function full_line_range(source::SourceFile, byte_index::Int)::UnitRange{Int}
    first_byte, last_byte = source_line_range(source, byte_index)
    return first_byte:last_byte
end

"""
Return the byte range in the source code of line `line_nr`, without the whitespace at its
start and end, and without the line terminator. The range is empty if the line is blank.

The range ends on the first byte of the last character, so it is a valid index range of the
source code, as the ranges of the green leaves are: `source.code[range]` is the text.
"""
function trimmed_line_range(source::SourceFile, line_nr::Int)::UnitRange{Int}
    code = source.code
    starts = source.line_starts
    line = SubString(code, starts[line_nr], prevind(code, starts[line_nr+1]))
    first_byte = starts[line_nr] + ncodeunits(line) - ncodeunits(lstrip(line))
    trimmed_bytes = ncodeunits(strip(line))
    if trimmed_bytes == 0
        return first_byte:(first_byte - 1)
    end
    # The last byte of the text may be in the middle of its last character.
    return first_byte:thisind(code, first_byte + trimmed_bytes - 1)
end

"Whether line `line_nr` of `source` is empty, or has nothing but whitespace."
function is_blank_line(source::SourceFile, line_nr::Int)::Bool
    return isempty(trimmed_line_range(source, line_nr))
end

end # module LineHelpers
