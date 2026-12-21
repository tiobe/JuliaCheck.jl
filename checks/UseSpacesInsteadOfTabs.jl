module UseSpacesInsteadOfTabs

using ...LineHelpers: source_lines

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "use-spaces-instead-of-tabs"
Analysis.severity(::Check) = 7

"The synopsis of the rule."
const SYNOPSIS = "Use spaces instead of tabs for indentation"

""" Regular expression matching spaces at the beginning of the string. """
const REGEX = r"^(\s*)\t+.*"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"toplevel", node -> begin
        for (linenr, line) in source_lines(node.source)
            m = match(REGEX, line)
            if ! isnothing(m)
                offset::Int = length(m.captures[1])
                linepos = (linenr, offset + 1)
                # Note: `offset` counts characters, so this is only the byte position of the
                # tab if the indentation before it is ASCII.
                start = line.offset + 1
                bufferrange = range(start + offset, length=1)
                report_violation(ctxt, this, linepos, bufferrange, SYNOPSIS)
            end
        end
    end)
    return nothing
end

end # module UseSpacesInsteadOfTabs
