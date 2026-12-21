module JSONViolationPrinter

using ...Analysis: Violation, severity, id, synopsis
using JSON3
using JuliaSyntax: filename, source_location
using ..Output

struct ViolationPrinter <: Output.ViolationPrinter end
Output.shorthand(::ViolationPrinter) = "json"
Output.requiresfile(::ViolationPrinter) = true

Base.@kwdef struct ViolationOutput
    line_start::Int64
    column_start::Int64
    line_end::Int64
    column_end::Int64
    filename::String
    severity::Int64
    rule_id::String
    summary::String
    user_message::String
    url::String
end

"""
The index of the character where the range of the violation ends. A range may end on the
last byte of its text, which is inside the last character if it takes more than one byte,
and the column of that byte is the one of the next character.
"""
function _last_character(violation::Violation)::Int
    # `thisind` of a `SourceFile` takes the indices of the file, which start at
    # `first_index` and not at 1, as `source_location` does.
    return thisind(violation.sourcefile, violation.bufferrange.stop)
end

_append_period(s::String) = endswith(s, ".") ? s : s * "."

function _violation_output(v::Violation)::ViolationOutput
    l_end, c_end = source_location(v.sourcefile, _last_character(v))
    return ViolationOutput(
        line_start=v.linepos[1],
        column_start=v.linepos[2],
        line_end=l_end,
        column_end=c_end + 1,
        filename=filename(v.sourcefile),
        severity=severity(v.check),
        rule_id=id(v.check),
        user_message=_append_period(v.msg),
        summary=_append_period(synopsis(v.check)),
        url=""
    )
end

function Output.print_violations(this::ViolationPrinter, outputfile::String, violations::Vector{Violation})::Nothing
    output_violations = [_violation_output(v) for v in violations]
    io = open(outputfile, "w")
    JSON3.pretty(io, output_violations)
    close(io)
    return nothing
end

end # module JSONViolationPrinter
