module ConsistentLineEndings

using JuliaSyntax: SourceFile, JuliaSyntax as JS
using ...LineHelpers: full_line_range
using ...Properties: is_root_node

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "consistent-line-endings"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Make sure that the line endings are consistent within a file"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

struct LineEnding
    name::String
    pattern::Regex
end

"Line ending options we consider, the most common one present is 'correct' for a file"
const LINE_END_OPTIONS = [
    LineEnding("CRLF", r"\r\n"),
    LineEnding("CR", r"\r(?!\n)"),
    LineEnding("LF", r"(?<!\r)\n")
]

function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    matches = map(
        le -> (le, collect(eachmatch(le.pattern, node.source.code))), LINE_END_OPTIONS
    )
    # Of endings that are equally common, the last one of the options is seen as correct.
    most_common_le = argmax(m -> length(m[2]), reverse(matches))
    incorrect_newline_matches = filter(!=(most_common_le), matches)

    for incorrect_newline_type in incorrect_newline_matches
        for match in incorrect_newline_type[2]
            line = JS.source_line(node.source, match.offset)
            range = full_line_range(node.source, match.offset)
            found, expected = incorrect_newline_type[1].name, most_common_le[1].name
            report_violation(ctxt, this, (line, 0), range,
                "Inconsistent line ending $found, should match rest of the file " *
                "($expected)")
        end
    end
    return nothing
end

end # module ConsistentLineEndings
