module IndentationLevelsAreFourSpaces

using ...Properties: is_root_node
using ...IndentationHelpers: INDENT_WIDTH, indentation_width

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "indentation-levels-are-four-spaces"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Indentation should be a multiple of four spaces"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> begin
        for gl in ctxt.greenleaves
            # We will inspect nodes of kind [NewlineWs] containing indentation spaces
            # and possibly (most of the time, in fact) starting with a line break, but
            # not ending with one.
            if kind(gl) != K"NewlineWs"
                continue
            end
            text = sourcetext(gl)
            indenttext = replace(text, r" *\r?\n(.*)" => s"\1")

            # Tabs are flagged by another rule. To prevent double report, `indentation_width`
            # counts a tab as one level of indentation, like the helpers of the other
            # indentation rules do.
            indentation = indentation_width(indenttext)
            if rem(indentation, INDENT_WIDTH) > 0
                rng = range(gl.range.stop - length(indenttext) + 1; length=length(indenttext))
                pos = source_location(n.source, rng.start)
                report_violation(ctxt, this, pos, rng, synopsis(this))
            end
        end
    end)

    return nothing
end

end # module IndentationLevelsAreFourSpaces
