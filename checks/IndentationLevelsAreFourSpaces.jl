module IndentationLevelsAreFourSpaces

using ...CharacterHelpers: without_byte_order_mark
using ...IndentationHelpers: INDENT_WIDTH, indentation_length, indentation_width,
    is_lined_up
using ...LineHelpers: is_blank_line
using ...Properties: is_root_node

include("_common.jl")

struct Check <: Analysis.Check end
Analysis.id(::Check) = "indentation-levels-are-four-spaces"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Indentation should be a multiple of four spaces"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> begin
        last_leaf_start = lastindex(n.source.code)
        for gl in ctxt.greenleaves
            # The first line of the file has no line break before it: its indentation is
            # the [Whitespace] leaf at the very start of the file, if something follows it.
            starts_file = gl.range.start == 1 && gl.range.stop < last_leaf_start
            first_line = kind(gl) == K"Whitespace" && starts_file
            # We will inspect nodes of kind [NewlineWs] containing indentation spaces
            # and possibly (most of the time, in fact) starting with a line break, but
            # not ending with one.
            if kind(gl) != K"NewlineWs" && !first_line
                continue
            end
            text = sourcetext(gl)
            # The indentation is what follows the last line break of the leaf, not the white
            # space before it: trailing white space of the previous line.
            line_break = something(findlast('\n', text), 0)
            indenttext = SubString(text, line_break + 1)
            if first_line
                # A byte order mark at the start of the file is not indentation.
                indenttext = without_byte_order_mark(indenttext)
            end

            # Tabs are flagged by another rule. To prevent double report, a tab counts as
            # one level of indentation in `indentation_width`, like in the helpers of the
            # other indentation rules. Only spaces and tabs are indentation: other white
            # space, like a no-break space, is not, and another rule reports it too.
            indentation = indentation_width(indenttext)
            if rem(indentation, INDENT_WIDTH) > 0
                # The range covers the spaces and tabs, which take one byte each.
                first_byte = gl.range.start + ncodeunits(text) - ncodeunits(indenttext)
                rng = range(first_byte; length=indentation_length(indenttext))
                pos = source_location(n.source, rng.start)
                # A line of white space only has no indentation: its white space is trailing
                # white space, which `omit-trailing-white-space` reports.
                # A line that continues a statement can be indented to line up with what
                # it continues, like the arguments of a function.
                code_byte = last(rng) + 1
                blank = is_blank_line(n.source, pos[1])
                if !blank && !is_lined_up(n.source, n.raw, code_byte)
                    report_violation(ctxt, this, pos, rng, synopsis(this))
                end
            end
        end
    end)

    return nothing
end

end # module IndentationLevelsAreFourSpaces
