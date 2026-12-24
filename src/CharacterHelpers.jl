module CharacterHelpers

using Unicode: normalize

export BYTE_ORDER_MARK
export codepoint_label
export is_visible
export non_ascii_chars
export without_byte_order_mark

"""
The byte order mark. Some editors write it at the start of a file; nobody types it, and
JuliaSyntax sees it as white space. At the start of a file it is not a character of the
code. Anywhere else it is a zero-width no-break space. It is built from its code point
because an invisible character in the source is unreadable.
"""
const BYTE_ORDER_MARK = Char(0xFEFF)

"""
A view on `text` without the byte order mark at its start, if there is one. Only the first
character is looked at, and only one mark is removed: the rules that call this pass the
text that starts at the start of the file, where a mark is not part of the code.
"""
function without_byte_order_mark(text::AbstractString)::SubString
    first_byte = startswith(text, BYTE_ORDER_MARK) ? nextind(text, 1) : 1
    return SubString(text, first_byte)
end

"""
Return the non-ASCII characters of `text`, in order, as `(byte_range, char)` tuples, where
`byte_range` is the range of the bytes of `char` in `text`. It is empty if `text` is ASCII.

Characters and bytes differ for non-ASCII text, and byte ranges are what `report_violation`
expects, which is why the range is given: `ω` takes two bytes, so in `"ωω"` the second one
is at `3:4`. The ranges are relative to `text`, so for a view on a larger string, like a
`SubString`, they start from its own first byte.
"""
function non_ascii_chars(text::AbstractString)::Vector{Tuple{UnitRange{Int}, Char}}
    found = Tuple{UnitRange{Int}, Char}[]
    isascii(text) && return found
    for (first_byte, char) in pairs(text)
        isascii(char) && continue
        push!(found, (first_byte:first_byte + ncodeunits(char) - 1, char))
    end
    return found
end

"""
Whether `char` draws a glyph of its own, so that it can be shown in a message.
Control and format characters (such as the byte order mark), spaces, characters of zero
width (combining marks attach to the quote next to them) and the "default ignorable" ones
of Unicode (variation selectors, the Hangul fillers, ...) do not. Showing one of them
would put an invisible character in the message.
"""
function is_visible(char::Char)::Bool
    if !isprint(char) || isspace(char)
        return false
    end

    return textwidth(char) > 0 && !isempty(normalize(string(char), stripignore=true))
end

"""
The code point of `char` in the usual notation: `U+` and at least four hexadecimal digits
in upper case, as in `U+2208` for `∈` and `U+1F600` for `😀`. It is made of ASCII only,
whatever `char` is.
"""
function codepoint_label(char::Char)::String
    return "U+" * uppercase(string(UInt32(char), base=16, pad=4))
end

end # module CharacterHelpers
