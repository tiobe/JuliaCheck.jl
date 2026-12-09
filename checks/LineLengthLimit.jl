module LineLengthLimit

using ...LineHelpers: each_source_line, byte_range_from_char
using ...Properties: MAX_LINE_LENGTH, is_root_node

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "line-length-limit"
Analysis.severity(::Check) = 9
function Analysis.synopsis(::Check)::String
    return "A line of Julia code contains $MAX_LINE_LENGTH characters or less."
end

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report every line of the source text (code, comments, docstrings, strings, ...) that is
longer than `MAX_LINE_LENGTH` characters. The line terminator does not count, and neither
do bytes: a character outside ASCII counts as one.
The violation covers the part of the line that exceeds the limit.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    for (line_nr, line) in each_source_line(node.source)
        # Cheap test first: a line within the limit in bytes is within it in characters.
        if ncodeunits(line) > MAX_LINE_LENGTH && length(line) > MAX_LINE_LENGTH
            first_excess = MAX_LINE_LENGTH + 1
            report_violation(ctxt, this, (line_nr, first_excess),
                byte_range_from_char(line, first_excess),
                "Line is $(length(line)) characters long, the limit is $MAX_LINE_LENGTH.")
        end
    end
    return nothing
end

end # module LineLengthLimit
