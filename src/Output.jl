module Output

import ..Analysis: Violation
import InteractiveUtils: subtypes
using JuliaSyntax: source_location

export AbstractViolationPrinter,
    end_position,
    get_available_printers,
    parse_output_file_arg,
    print_violations,
    requiresfile,
    select_violation_printer,
    shorthand

"The abstract base type for all violation printers."
abstract type AbstractViolationPrinter end

function shorthand(::AbstractViolationPrinter)
    return error("shorthand() not implemented for this violation printer")
end

function requiresfile(::AbstractViolationPrinter)
    return error("requiresfile() not implemented for this violation printer")
end

function print_violations(
    ::AbstractViolationPrinter, outputfile::String, violations::Vector{Violation}
)
    return error("print_violations() not implemented for this violation printer")
end

"""
Like `print_violations` without `left_out`, which is the number of findings that `--diff`
left out, or `nothing` without it, for the printers that say so.
"""
function print_violations(
    printer::AbstractViolationPrinter, outputfile::String, violations::Vector{Violation},
    left_out::Union{Int, Nothing}
)
    return print_violations(printer, outputfile, violations)
end

"""
The line where the range of the violation ends, and the column after its last character. A
range may end on the last byte of its text, which is inside the last character if it takes
more than one byte, and the column of that byte is the one of the next character.
"""
function end_position(violation::Violation)::Tuple{Int, Int}
    # `thisind` of a `SourceFile` takes the indices of the file, which start at
    # `first_index` and not at 1, as `source_location` does.
    last_character = thisind(violation.sourcefile, violation.bufferrange.stop)
    line, column = source_location(violation.sourcefile, last_character)
    return (line, column + 1)
end

"Load all violation printers in printers directory."
function discover_violation_printers()::Nothing
    violation_printers_path = joinpath(@__DIR__, "printers")
    # Mark directory contents as precompilation dependency
    include_dependency(violation_printers_path)
    for file in filter(f -> endswith(f, ".jl"), readdir(violation_printers_path, join=true))
        try
            include(file)
            include_dependency(file)
        catch exception
            @warn "Failed to load violation printer '$(basename(file))':" exception
        end
    end
    return nothing
end

function select_violation_printer(output_arg::String)::AbstractViolationPrinter
    for printer in get_available_printers()
        if output_arg == shorthand(printer)
            return printer
        end
    end
    throw(ArgumentError("Unknown violation printer type: $output_arg"))
    return nothing
end

function parse_output_file_arg(
    violation_printer::AbstractViolationPrinter, output_file_arg::Union{String, Nothing}
)::String
    if isnothing(output_file_arg)
        if requiresfile(violation_printer)
            shorthand_msg = shorthand(violation_printer)
            throw(ArgumentError("$(shorthand_msg) output requires an output file."))
        end
        return ""
    end
    io = open(output_file_arg, "w")
    if ! iswritable(io)
        error("Cannot write to $(output_file_arg).")
    end
    close(io)
    return output_file_arg
end

get_available_printers() = map(p -> p(), subtypes(AbstractViolationPrinter))

end # module Output
