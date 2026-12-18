module OmitTrailingWhiteSpace

using ...Properties: is_root_node

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "omit-trailing-white-space"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Omit spaces at the end of a line"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report each run of spaces that is followed by a line terminator, `\\n` or `\\r\\n`. The range
is the spaces alone, without the terminator. They are ASCII, one byte each, so the range
ends on the last space and its end needs no care for multi-byte characters. The line and
the column, in characters, are computed from the start of the range.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    for m in eachmatch(r" +(?=\r?\n)", node.source.code)
        report_violation(ctxt, this, m.offset:m.offset + ncodeunits(m.match) - 1, synopsis(this))
    end
    return nothing
end

end # module OmitTrailingWhiteSpace
