module UseSpacesInsteadOfTabs

using ...LineHelpers: source_lines

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "use-spaces-instead-of-tabs"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Use spaces instead of tabs for indentation"

"""
Regular expression matching a line with a tab in its indentation. It captures what is before
the first tab: white space that is not a tab.
"""
const REGEX = r"^([^\S\t]*)\t"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"toplevel", node -> begin
        for (linenr, line) in source_lines(node.source)
            m = match(REGEX, line)
            if ! isnothing(m)
                indentation = m.captures[1]
                # The column counts characters, and the buffer range counts bytes.
                linepos = (linenr, length(indentation) + 1)
                bufferrange = range(line.offset + 1 + ncodeunits(indentation), length=1)
                report_violation(ctxt, this, linepos, bufferrange, synopsis(this))
            end
        end
    end)
    return nothing
end

end # module UseSpacesInsteadOfTabs
