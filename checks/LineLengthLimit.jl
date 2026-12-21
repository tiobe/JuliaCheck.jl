module LineLengthLimit

using ...LineHelpers: source_lines, byte_range_from_char
using ...Properties: MAX_LINE_LENGTH, is_root_node

include("_common.jl")

"""
The check has one option, `max_line_length`: the number of characters that a line may have,
`MAX_LINE_LENGTH` by default. Set it from the command line with
`--option line-length-limit:max_line_length=100`, or with `--enable` and the same
setting, which checks only this rule.
"""
struct Check<:Analysis.Check
    max_line_length::Int

    function Check(; max_line_length::Int=MAX_LINE_LENGTH)
        if max_line_length < 1
            throw(ArgumentError("max_line_length must be 1 or more: $max_line_length"))
        end
        return new(max_line_length)
    end
end
Analysis.id(::Check) = "line-length-limit"
Analysis.severity(::Check) = 9
Analysis.options(::Type{Check}) = (max_line_length=Int,)

"""
The synopsis of the rule. It is the same whatever the option `max_line_length` is: it names
the default limit, and the message of each violation gives the limit that is in use.
"""
const SYNOPSIS = "A line of Julia code is limited to $MAX_LINE_LENGTH characters by default"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report every line of the source text (code, comments, docstrings, strings, ...) that is
longer than `this.max_line_length` characters. The line terminator does not count, and
neither do bytes: a character outside ASCII counts as one.
The violation covers the part of the line that exceeds the limit.
"""
function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    for (line_nr, line) in source_lines(node.source)
        # Cheap test first: a line within the limit in bytes is within it in characters.
        limit = this.max_line_length
        if ncodeunits(line) > limit && length(line) > limit
            first_excess = limit + 1
            report_violation(ctxt, this, (line_nr, first_excess),
                byte_range_from_char(line, first_excess),
                "Line is $(length(line)) characters long, the limit is $limit.")
        end
    end
    return nothing
end

end # module LineLengthLimit
