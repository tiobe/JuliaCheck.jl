module NewlineAtFileEnd

using JuliaSyntax
using ...LineHelpers: full_line_range
using ...Properties: is_root_node

include("_common.jl")

"A newline: the `\\r\\n` of Windows is one, so the match is atomic."
const NEWLINE_REGEX = r"(?>\r\n|\r|\n)"

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "newline-at-file-end"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Single newline at the end of file"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    text = node.source.code
    # An empty file has no line that lacks its newline.
    if !isempty(text) && !endswith(text, r"[\r\n]")
        last_byte = ncodeunits(text)
        line = JuliaSyntax.source_line(node.source, last_byte)
        range = full_line_range(node.source, last_byte)
        report_violation(ctxt, this, (line, 0), range, "No newline found at end of file")
    else
        _check_blank_lines(this, ctxt, text)
    end
    return nothing
end

"""
Report the blank lines at the end of the file, lines with only white space included: the
white space that the file ends with has one newline, which ends its last line.
"""
function _check_blank_lines(
    this::Check, ctxt::AnalysisContext, text::AbstractString
)::Nothing
    after_content = ncodeunits(rstrip(text)) + 1
    newlines = collect(eachmatch(NEWLINE_REGEX, SubString(text, after_content)))
    if length(newlines) >= 2
        # From the first blank line, the one after the newline of the last line, to the end.
        first_blank = after_content + newlines[1].offset - 1 + ncodeunits(newlines[1].match)
        report_violation(ctxt, this, first_blank:ncodeunits(text),
                "Blank lines found at end of file")
    end
    return nothing
end

end # module NewlineAtFileEnd
