module AvoidNonAsciiCharacters

using JuliaSyntax: GreenNode, JuliaSyntax as JS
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

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report every non-ASCII character in the code: identifiers, operators and macro names.
Comments and the contents of strings and character literals are exempt, but code that is
interpolated in a string is code and is checked. The exception is a command string, see
`TEXT_KINDS`: its interpolation is exempt too.

This walks the green tree from the root rather than registering an action on the leaves,
because actions are not run inside `quote` blocks and `@eval`, and comments are not
syntax nodes at all.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    _check_green(this, ctxt, node.source.code, node.raw, node.position)
    return nothing
end

"""
Check `green`, which starts at byte `first_byte` of `code`, and everything below it.
"""
function _check_green(
    this::Check,
    ctxt::AnalysisContext,
    code::AbstractString,
    green::GreenNode,
    first_byte::Int
)::Nothing
    if JS.is_leaf(green)
        if !(kind(green) in TEXT_KINDS)
            _report_non_ascii(this, ctxt, code, first_byte, Int(JS.span(green)))
        end
        return nothing
    end
    for child in JS.children(green)
        _check_green(this, ctxt, code, child, first_byte)
        first_byte += JS.span(child)
    end
    return nothing
end

"""
Report each non-ASCII character in the `nbytes` bytes of `code` that start at `first_byte`.
Each gets its own violation, covering exactly that character.
"""
function _report_non_ascii(
    this::Check,
    ctxt::AnalysisContext,
    code::AbstractString,
    first_byte::Int,
    nbytes::Int
)::Nothing
    nbytes == 0 && return nothing
    # The last byte of the token may be inside a multi-byte character, and `SubString`
    # only accepts the first byte of a character as its end, hence `thisind`.
    last_byte = thisind(code, first_byte + nbytes - 1)
    token = SubString(code, first_byte, last_byte)
    isascii(token) && return nothing
    for (offset, char) in pairs(token)
        isascii(char) && continue
        char_start = first_byte + offset - 1
        codepoint = uppercase(string(UInt32(char), base=16, pad=4))
        report_violation(ctxt, this, char_start:char_start + ncodeunits(char) - 1,
            "Non-ASCII character '$char' (U+$codepoint)")
    end
    return nothing
end

end # module AvoidNonAsciiCharacters
