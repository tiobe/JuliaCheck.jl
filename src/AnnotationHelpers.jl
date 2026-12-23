"""
Reads the comments that silence rules on one line:

    x = f()  # juliacheck: ignore rule-id other-rule-id
    # juliacheck: ignore rule-id -- why the rule does not apply here

A comment at the end of a line of code is about that line. A comment on a line of its own is
about every line down to the next one that has code, and that one.
"""
module AnnotationHelpers

using JuliaSyntax: @K_str, @KSet_str, SourceFile, kind, source_location
using JuliaSyntax: tokenize, untokenize

export silenced_rules

"The text of a comment that silences rules, without the characters that make it a comment."
const ANNOTATION_REGEX = r"^juliacheck\s*:\s*ignore\s+(?<rest>.*)$"i

"The rule ids that each line of `code` silences. A line that silences none has no entry."
function silenced_rules(code::AbstractString)::Dict{Int, Set{String}}
    annotations, code_lines = _scan(code)
    silenced = Dict{Int, Set{String}}()
    last_line = count('\n', code) + 1
    for (line, ids) in annotations
        # The line of the comment if it has code, or down to the next one that has it.
        index = searchsortedfirst(code_lines, line)
        stop = index <= length(code_lines) ? code_lines[index] : last_line
        for covered in line:stop
            union!(get!(Set{String}, silenced, covered), ids)
        end
    end
    return silenced
end

"""
The annotations of `code`, as the line and the ids of each, and the sorted numbers of the
lines that have code. The tokenizer tells comments apart from the text of strings.
"""
function _scan(code::AbstractString)
    source = SourceFile(code)
    line_of(position) = first(source_location(source, position))
    tokens = collect(tokenize(code))
    comments = filter(t -> kind(t) == K"Comment", tokens)
    annotations = map(comments) do comment
        ids = _annotated_ids(untokenize(comment, code))
        return line_of(first(comment.range)) => ids
    end
    filter!(annotation -> !isempty(last(annotation)), annotations)

    trivia = KSet"Comment Whitespace NewlineWs"
    code_tokens = filter(t -> !(kind(t) in trivia), tokens)
    spans = map(code_tokens) do token
        # A string can cover several lines, and each of them has code.
        stop = thisind(code, last(token.range))
        start = first(token.range)
        return line_of(start):line_of(stop)
    end
    lines = collect(Int, Iterators.flatten(spans))
    return annotations, unique!(lines)
end

"""
The rule ids that a comment silences, which is none if it is not an annotation. The ids are
separated by white space, and end at a `--` or a `#`, which starts a reason. A `#= =#`
comment is only read if it is on one line.
"""
function _annotated_ids(comment::AbstractString)::Vector{String}
    if occursin('\n', comment)
        return String[]
    end
    is_block = startswith(comment, "#=")
    text = is_block ? chopsuffix(chopprefix(comment, "#="), "=#") : lstrip(comment, '#')
    annotation = match(ANNOTATION_REGEX, strip(text))
    if isnothing(annotation)
        return String[]
    end
    is_id(word) = !startswith(word, r"--|#")
    words = split(annotation[:rest])
    return collect(String, Iterators.takewhile(is_id, words))
end

end # module AnnotationHelpers
