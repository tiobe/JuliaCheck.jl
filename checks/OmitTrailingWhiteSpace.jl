module OmitTrailingWhiteSpace

using ...Properties: is_root_node

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "omit-trailing-white-space"
Analysis.severity(::Check) = 7

"The synopsis of the rule."
const SYNOPSIS = "Omit white space at the end of a line"

"""
A run of horizontal white space at the end of a line: the spaces and tabs, and the other
characters that are white space but do not end a line, such as the no-break space. The line
ends with `\\n` or `\\r\\n`, or with the end of the file, so the last line is checked even if
it has no line terminator.
"""
const TRAILING_WHITE_SPACE = r"\h+(?=\r?\n|\z)"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report each run of white space at the end of a line, see `TRAILING_WHITE_SPACE`. The range
is the white space alone, without the line terminator, and ends on the first byte of its
last character, which is where it ends if that character takes one byte, as a space and a
tab do. The line and the column, in characters, are computed from the start of the range.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    code = node.source.code
    for m in eachmatch(TRAILING_WHITE_SPACE, code)
        last_character = thisind(code, m.offset + ncodeunits(m.match) - 1)
        report_violation(ctxt, this, m.offset:last_character, SYNOPSIS)
    end
    return nothing
end

end # module OmitTrailingWhiteSpace
