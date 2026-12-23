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

export annotation_problems,
    silenced_rules

"The start of the text of a comment that is meant for JuliaCheck."
const PREFIX_REGEX = r"^juliacheck\s*:"i

"The text of a comment that silences rules, without the characters that make it a comment."
const ANNOTATION_REGEX = r"^juliacheck\s*:\s*ignore\s+(?<rest>.*)$"i

"The rule ids that each line of `code` silences. A line that silences none has no entry."
function silenced_rules(code::AbstractString)::Dict{Int, Set{String}}
    annotations, code_lines = _scan(code)
    silenced = Dict{Int, Set{String}}()
    last_line = count('\n', code) + 1
    for (line, ids) in filter(annotation -> !isempty(last(annotation)), annotations)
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
What is wrong with the annotations of `code`, as the line and a message for each problem.
`known_ids` has the ids of all rules. An annotation with a problem does not stop the run: it
only silences nothing, or less than it was meant to.
"""
function annotation_problems(
    code::AbstractString, known_ids::Vector{String}
)::Vector{Pair{Int, String}}
    annotations, _ = _scan(code)
    problems = map(annotations) do (line, ids)
        if isempty(ids)
            return [line => "Expected `juliacheck: ignore rule-id ...` on one line."]
        end
        unknown = filter(id -> !(id in known_ids), ids)
        return [line => _unknown_message(id, known_ids) for id in unknown]
    end
    return reduce(vcat, problems; init=Pair{Int, String}[])
end

"The message for an id that is not a rule, with the rule that was probably meant."
function _unknown_message(id::String, known_ids::Vector{String})::String
    distances = [_edit_distance(lowercase(id), known) for known in known_ids]
    distance, index = findmin(distances)
    # More than a few wrong characters is not a typing mistake.
    hint = distance <= div(length(id), 4) ? "Did you mean `$(known_ids[index])`?" :
        "A reason starts with `--`."
    return "Unknown rule `$id`. $hint"
end

"The number of characters to insert, delete or replace to turn `a` into `b`."
function _edit_distance(a::String, b::String)::Int
    target = collect(b)
    # The distances from the start of `a` that is read to each start of `b`.
    row = collect(0:length(target))
    for (i, char) in enumerate(a)
        diagonal = row[1]
        row[1] = i
        for (j, other) in enumerate(target)
            replaced = diagonal + (char == other ? 0 : 1)
            diagonal = row[j+1]
            row[j+1] = min(replaced, row[j] + 1, diagonal + 1)
        end
    end
    return last(row)
end

"""
The annotations of `code`, as the line and the ids of each, and the sorted numbers of the
lines that have code. An annotation that cannot be read has no ids. The tokenizer tells
comments apart from the text of strings.
"""
function _scan(code::AbstractString)
    # Most files have no annotation, and then there is nothing to tokenize them for.
    if !occursin(r"juliacheck"i, code)
        return Pair{Int, Vector{String}}[], Int[]
    end
    source = SourceFile(code)
    line_of(position) = first(source_location(source, position))
    tokens = collect(tokenize(code))
    comments = map(filter(t -> kind(t) == K"Comment", tokens)) do comment
        ids = _annotated_ids(untokenize(comment, code))
        return line_of(first(comment.range)) => ids
    end
    annotations = Pair{Int, Vector{String}}[
        line => ids for (line, ids) in comments if !isnothing(ids)
    ]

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
The rule ids that a comment silences, or nothing if it is not meant for JuliaCheck. The ids
are separated by white space, and end at a `--` or a `#`, which starts a reason. There are
no ids if the comment is meant for JuliaCheck and cannot be read, such as a `#= =#` comment
of several lines.
"""
function _annotated_ids(comment::AbstractString)::Union{Vector{String}, Nothing}
    is_block = startswith(comment, "#=")
    body = is_block ? chopsuffix(chopprefix(comment, "#="), "=#") : lstrip(comment, '#')
    text = strip(body)
    if !occursin(PREFIX_REGEX, text)
        return nothing
    end
    annotation = match(ANNOTATION_REGEX, text)
    if isnothing(annotation) || occursin('\n', comment)
        return String[]
    end
    is_id(word) = !startswith(word, r"--|#")
    words = split(annotation[:rest])
    return collect(String, Iterators.takewhile(is_id, words))
end

end # module AnnotationHelpers
