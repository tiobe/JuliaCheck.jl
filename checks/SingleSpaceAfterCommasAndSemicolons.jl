module SingleSpaceAfterCommasAndSemicolons

include("_common.jl")

using ...Properties: is_root_node
using ...SyntaxNodeHelpers
using ...WhitespaceHelpers: find_whitespace_range

"A `;;`, and not a longer run, with nothing but a comment after it on its line."
const LINE_CONTINUATION = r"^;;[ \t]*(\r?\n|#(?!=))"

"""
The kinds of token in which a `,` or `;` is text and not punctuation. No identifier has one,
except a name that is written as a string, like `var"a,b"`.
"""
const TEXT_KINDS = KSet"Char Comment String CmdString Identifier"

struct Check <: Analysis.Check end
Analysis.id(::Check) = "single-space-after-commas-and-semicolons"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Commas and semicolons are followed, but not preceded, by a space"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, node -> begin
        code = node.source.code
        report_if_space(pos::Int, forward::Bool, shouldhave::Integer, msg::String)::Nothing = begin
            range = find_whitespace_range(code, pos; forward)
            if length(range) != shouldhave && !contains(code[range], '\n') # skip check if range contains a newline
                report_violation(ctxt, this,
                    source_location(node.source, range.start),
                    range,
                    msg
                    )
            end
            return nothing
        end
        for m in eachmatch(r"[;,]", code) # Find each occurrence in code
            pos = m.offset
            leaf = find_greenleaf(ctxt, pos) # Find the GreenLeaf containing the character
            if kind(leaf.node) ∉ TEXT_KINDS
                if !_continues_line(code, pos)
                    report_if_space(pos, false, 0, "Unexpected whitespace")
                end
                if !_needs_no_space_after(code, pos)
                    report_if_space(pos, true, 1, "Expected single whitespace")
                end
            end
        end
    end)
    return nothing
end

"""
Whether no space is wanted after the character at byte `pos` of `code`, because it is a `;`
of a run like `;;` or `;;;` in an array: the run is one separator, so there is no space inside
it, and none between it and the `]` that closes the array, as in `[x;;]`.
"""
function _needs_no_space_after(code::AbstractString, pos::Integer)::Bool
    if code[pos] != ';'
        return false
    end
    is_at(index::Integer, char::Char) = 1 <= index <= ncodeunits(code) &&
        codeunit(code, index) == UInt8(char)
    return is_at(pos + 1, ';') || (is_at(pos - 1, ';') && is_at(pos + 1, ']'))
end

"""
Whether the `;` at byte `pos` of `code` starts a `;;` that ends its line, maybe before a
comment. That is how a row of an array is continued on the next line, as in `[1 2 ;;`, and the
Julia manual writes it with a space in front.
"""
function _continues_line(code::AbstractString, pos::Integer)::Bool
    return startswith(SubString(code, pos), LINE_CONTINUATION)
end

end # module SingleSpaceAfterCommasAndSemicolons
