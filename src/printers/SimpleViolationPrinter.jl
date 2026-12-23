module SimpleViolationPrinter

using ...Analysis: Violation, severity, id
using ..Output

struct ViolationPrinter <: Output.AbstractViolationPrinter end
Output.shorthand(::ViolationPrinter) = "simple"
Output.requiresfile(::ViolationPrinter) = false

function Output.print_violations(
    this::ViolationPrinter, outputfile::String, violations::Vector{Violation}
)::Nothing
    if length(violations) == 0
        println("No violations found.")
    else
        println("Found $(length(violations)) violations:")
        for (idx, v) in enumerate(violations)
            println("$(idx). Check: $(id(v.check)), Line/col: $(v.linepos), " *
                "Severity: $(severity(v.check)), Message: $(v.msg)")
        end
    end
    return nothing
end

end # module SimpleViolationPrinter
