module IndentationLevelsAreFourSpaces

using ...IndentationHelpers: INDENT_WIDTH, TAB_WIDTH
using ...LineHelpers: is_blank_line
using ...Properties: is_root_node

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
            # The indentation is what follows the last line break of the leaf, not the white
            # space before it: trailing white space of the previous line.
            line_break = something(findlast('\n', text), 0)
            indenttext = SubString(text, line_break + 1)

            # Tabs are flagged by another rule. To prevent double report, a tab counts as
            # one level of indentation, like in the helpers of the other indentation rules.
            # Other white space (a no-break space, say) counts as one column, which
            # `indentation_width` does not do: it stops at the first other character.
            indentation = sum(char -> char == '\t' ? TAB_WIDTH : 1, indenttext; init=0)
            if rem(indentation, INDENT_WIDTH) > 0
                # The range ends on the last character of the leaf, in bytes.
                first_byte = gl.range.start + ncodeunits(text) - ncodeunits(indenttext)
                rng = first_byte:gl.range.stop
                pos = source_location(n.source, rng.start)
                # A line of white space only has no indentation: its white space is trailing
                # white space, which `omit-trailing-white-space` reports.
                if !is_blank_line(n.source, pos[1])
                    report_violation(ctxt, this, pos, rng, synopsis(this))
                end
            end
        end
    end)

    return nothing
end

end # module IndentationLevelsAreFourSpaces
