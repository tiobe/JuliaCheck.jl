module LineHelpers

using JuliaSyntax: SourceFile

export each_source_line, byte_range_from_char

"""
Iterate over the lines of `source` as `(line_nr, text)` tuples.

`text` is a view on the source code, without its line terminator (`\\n` or `\\r\\n`), so
`length(text)` is the number of characters a user sees on the line. Because it is a view,
`text.offset` locates it in the source code, which `byte_range_from_char` relies on.

Only `\\n` and `\\r\\n` end a line, as in `JuliaSyntax.SourceFile`; a file using lone `\\r`
as line ending is seen as a single line.
"""
function each_source_line(source::SourceFile)
    code = source.code
    starts = source.line_starts
    # The last `line_starts` entry is a sentinel past the end, not the start of a line.
    return (
        (line_nr, chomp(SubString(code, starts[line_nr], starts[line_nr+1] - 1)))
        for line_nr in 1:length(starts) - 1
    )
end

"""
Return the byte range in the source code of the part of `line` that starts at character
`char_nr` (counting from 1) and runs to the end of the line.

`line` must come from `each_source_line`, and `char_nr` must not exceed `length(line)`.
Characters and bytes differ for non-ASCII text, which is why this conversion exists: byte
ranges are what `report_violation` expects, but rules usually reason in characters.
"""
function byte_range_from_char(line::SubString, char_nr::Int)::UnitRange{Int}
    first_byte = nextind(line, 0, char_nr)
    return (line.offset + first_byte):(line.offset + ncodeunits(line))
end

end # module LineHelpers
