module AvoidNonAsciiCharacters

using ...CharacterHelpers: codepoint_label, is_visible, non_ascii_chars
using ...Properties: is_root_node

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "avoid-non-ascii-characters"
Analysis.severity(::Check) = 9
Analysis.synopsis(::Check) = "Avoid non-ascii characters such as ∈, ∉, ≈, ≠, ≤, ≥"

"""
The kinds of token that are text instead of code: comments, and the contents of strings
(including docstrings, command strings and string macros) and character literals.
Non-ASCII characters are fine there, since they are data and not something to type.

A command string is one token for JuliaSyntax, with its interpolation (`\$(x)`) unparsed
inside it, so what is interpolated in a command is exempt as well. In an ordinary string
the interpolation is parsed into code, which is checked.
"""
const TEXT_KINDS = KSet"Comment String CmdString Char"

"""
The byte order mark. Some editors write it at the start of a file; nobody types it, and
JuliaSyntax sees it as whitespace. At the start of a file it is not reported. Anywhere
else it is a zero-width no-break space, which is reported like any other character.
It is built from its code point because an invisible character in the source is unreadable.
"""
const BYTE_ORDER_MARK = Char(0xFEFF)

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt))
    return nothing
end

"""
Report every non-ASCII character in the code: identifiers, operators and macro names.
Comments and the contents of strings and character literals are exempt, but code that is
interpolated in a string is code and is checked. The exception is a command string, see
`TEXT_KINDS`: its interpolation is exempt too. A byte order mark at the start of the file
is exempt as well, see `BYTE_ORDER_MARK`.

This goes over the green leaves instead of registering an action for syntax nodes,
because comments are not syntax nodes at all, and node actions are not run inside `quote`
blocks and `@eval`.
"""
function _check(this::Check, ctxt::AnalysisContext)::Nothing
    for leaf in ctxt.greenleaves
        kind(leaf) in TEXT_KINDS || _report_non_ascii(this, ctxt, leaf)
    end
    return nothing
end

"""
Report each non-ASCII character of `leaf`. Each gets its own violation, covering exactly
that character. The message shows the character itself only if it is visible, see
`is_visible`; the code point is always given.
"""
function _report_non_ascii(this::Check, ctxt::AnalysisContext, leaf::GreenLeaf)::Nothing
    isempty(leaf.range) && return nothing
    # The range ends at the first byte of the last character, where `SubString` can end.
    token = SubString(leaf.sourcefile.code, leaf.range.start, leaf.range.stop)
    for (token_range, char) in non_ascii_chars(token)
        # The range is relative to the token, and the violation's is to the source code.
        char_range = (leaf.range.start - 1) .+ token_range
        char == BYTE_ORDER_MARK && first(char_range) == 1 && continue
        description = is_visible(char) ? "character '$char'" : "invisible character"
        report_violation(ctxt, this, char_range,
            "Non-ASCII $description ($(codepoint_label(char)))")
    end
    return nothing
end

end # module AvoidNonAsciiCharacters
