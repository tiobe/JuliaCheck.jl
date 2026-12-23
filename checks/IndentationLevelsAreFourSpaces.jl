module IndentationLevelsAreFourSpaces

using ...CharacterHelpers: without_byte_order_mark
using ...IndentationHelpers: INDENT_WIDTH, indentation_length, indentation_width,
    is_lined_up
using JuliaSyntax: SourceFile
using ...LineHelpers: is_blank_line
using ...Properties: is_root_node

include("_common.jl")

"""
The check has one option, `align_with_any_item`, `true` by default: whether a continuation
line can be lined up with any item on the line of its bracket, and not only with the first.
"""
struct Check <: Analysis.AbstractCheck
    align_with_any_item::Bool

    Check(; align_with_any_item::Bool=true) = new(align_with_any_item)
end

Analysis.id(::Check) = "indentation-levels-are-four-spaces"
Analysis.severity(::Check) = 7
Analysis.options(::Type{Check}) = (align_with_any_item=Bool,)
Analysis.synopsis(::Check) = "Indentation should be a multiple of four spaces"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> begin
        last_leaf_start = lastindex(n.source.code)
        # The line and the indentation of the last line that is wrongly indented.
        previous = (0, 0)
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
                any_item = this.align_with_any_item
                if !blank && !is_lined_up(n.source, n.raw, code_byte; any_item)
                    # Lines that are wrong in the same way as the one above, like the rest
                    # of a block, are not reported again.
                    repeats = _continues_run(n.source, previous, pos[1], indentation)
                    repeats || report_violation(ctxt, this, pos, rng, synopsis(this))
                    previous = (pos[1], indentation)
                end
            end
        end
    end)

    return nothing
end

"""
Whether line `line` has the same indentation, `indentation`, as the line of `previous`, a
line and its indentation, and there is nothing but blank lines between them.
"""
function _continues_run(
    source::SourceFile, previous::Tuple{Int, Int}, line::Int, indentation::Int
)::Bool
    previous_line, previous_indentation = previous
    if previous_line == 0 || previous_indentation != indentation
        return false
    end
    return all(between -> is_blank_line(source, between), (previous_line + 1):(line - 1))
end

end # module IndentationLevelsAreFourSpaces
