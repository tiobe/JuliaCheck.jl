module Output

export AbstractViolationPrinter, get_available_printers, shorthand, requiresfile,
    print_violations,
        select_violation_printer, parse_output_file_arg

import ..Analysis: Violation
import InteractiveUtils: subtypes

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
