module SingleSpaceAfterCommasAndSemicolons

include("_common.jl")

using ...BracketHelpers: CLOSING_BRACKETS, OPENING_BRACKETS, is_in_checked_brackets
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

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "single-space-after-commas-and-semicolons"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) =
    "Commas and semicolons are followed, but not preceded, by a space"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, node -> begin
        code = node.source.code
        report_if_space(
            pos::Int, forward::Bool, shouldhave::Integer, msg::String
        )::Nothing = begin
            range = find_whitespace_range(code, pos; forward)
            # A range with a newline is not checked.
            if length(range) == shouldhave || contains(code[range], '\n')
                return nothing
            end

            if !_is_just_inside_brackets(ctxt, code, range)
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
            if !(kind(leaf.node) in TEXT_KINDS)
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
Whether the white space `range` of `code` is just inside a bracket that
`avoid-extraneous-whitespace-between-open-and-close-characters` checks, as in `f( ; a)`
and `(a,  )`: it is left to that rule.
"""
function _is_just_inside_brackets(
    ctxt::AnalysisContext, code::AbstractString, range::UnitRange{Int}
)::Bool
    if isempty(range)
        return false
    end
    is_one_of(index::Int, brackets) = checkbounds(Bool, code, index) &&
        any(bracket -> code[index] == only(bracket), brackets)
    opening = prevind(code, first(range))
    closing = nextind(code, last(range))
    after_opening = is_one_of(opening, OPENING_BRACKETS)
    if !after_opening && !is_one_of(closing, CLOSING_BRACKETS)
        return false
    end
    node = find_syntaxnode_at_position(ctxt, after_opening ? opening : closing)
    return !isnothing(node) && is_in_checked_brackets(node)
end

"""
Whether no space is wanted after the character at byte `pos` of `code`:
- a `,` or `;` that a closing bracket follows, as in `(1,)`, `f(x;)` and `[x;;]`;
- a `;` of a run like `;;` or `;;;` in an array: the run is one separator, so there is no
  space inside it.
"""
function _needs_no_space_after(code::AbstractString, pos::Integer)::Bool
    if pos == ncodeunits(code)
        return false
    end
    next = Char(codeunit(code, pos + 1))
    is_in_run = code[pos] == ';' && next == ';'
    return is_in_run || any(bracket -> next == only(bracket), CLOSING_BRACKETS)
end

"""
Whether the `;` at byte `pos` of `code` starts a `;;` that ends its line, maybe before a
comment. That is how a row of an array is continued on the next line, as in `[1 2 ;;`, and
the Julia manual writes it with a space in front.
"""
function _continues_line(code::AbstractString, pos::Integer)::Bool
    return startswith(SubString(code, pos), LINE_CONTINUATION)
end

end # module SingleSpaceAfterCommasAndSemicolons
