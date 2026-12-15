module CharacterHelpers

using Unicode: normalize

export codepoint_label, is_visible, non_ascii_chars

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
    return isprint(char) && !isspace(char) && textwidth(char) > 0 &&
        !isempty(normalize(string(char), stripignore=true))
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
