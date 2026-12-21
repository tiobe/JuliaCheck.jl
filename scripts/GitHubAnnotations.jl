"""
Reports the findings of JuliaCheck on a pull request as GitHub annotations.

It reads the findings that `julia -m JuliaCheck --output json` wrote, and the changes of the
pull request as `git diff --unified=0` gives them, and it keeps the findings that are on the
lines that the pull request changed: the findings on the other lines were there before the
pull request, and are not for its author to fix. For each finding it prints a workflow
command (`::error`, `::warning` or `::notice`), which GitHub shows on the line of the
finding, in the "Files changed" tab of the pull request and in the log of the job. It also
writes a table of all the findings to the summary of the job, `GITHUB_STEP_SUMMARY`.

GitHub shows at most 10 annotations of each level per step, and drops the others without a
word. The severity of a rule goes from 1 (most severe) to 9: 1 to 3 is reported as an error,
4 to 6 as a warning and 7 to 9 as a notice, so that the most severe findings come first
within their level, and the summary says how many findings are left out of the annotations.

Usage: `julia --project scripts/GitHubAnnotations.jl findings.json changes.diff`. The paths
of the findings are made relative to `GITHUB_WORKSPACE`, or to the current folder. The
exit code does not depend on the findings.
"""
module GitHubAnnotations

using JSON3

"The most annotations of one level that GitHub shows for a step."
const MAX_ANNOTATIONS_PER_LEVEL = 10

"The levels of the annotations, from the most to the least severe."
const LEVELS = ("error", "warning", "notice")

"The highest severity that is reported as an error."
const MAX_ERROR_SEVERITY = 3

"The highest severity that is reported as a warning."
const MAX_WARNING_SEVERITY = 6

"The header of a hunk of a diff: the first line and the number of lines in the new file."
const HUNK_HEADER = r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@"

struct Finding
    path::String
    line::Int
    column::Int
    end_line::Int
    end_column::Int
    severity::Int
    rule::String
    message::String
    summary::String
end

"The level of the annotation: error for severity 1 to 3, warning for 4 to 6, else notice."
function annotation_level(severity::Integer)::String
    severity <= MAX_ERROR_SEVERITY && return "error"
    severity <= MAX_WARNING_SEVERITY && return "warning"
    return "notice"
end

"The text of a message of a workflow command, in which `%`, CR and LF have a meaning."
function escape_data(text::AbstractString)::String
    return replace(text, "%" => "%25", "\r" => "%0D", "\n" => "%0A")
end

"The text of a property of a workflow command, in which `:` and `,` have a meaning too."
function escape_property(text::AbstractString)::String
    return replace(escape_data(text), ":" => "%3A", "," => "%2C")
end

"The path of a file as GitHub knows it: relative to the repository, with `/` as separator."
function repository_path(filename::AbstractString, root::AbstractString)::String
    return replace(relpath(abspath(filename), abspath(root)), '\\' => '/')
end

"The findings in the JSON file that JuliaCheck wrote, with the paths relative to `root`."
function read_findings(json_file::AbstractString, root::AbstractString)::Vector{Finding}
    return [
        Finding(
            repository_path(entry.filename, root),
            entry.line_start, entry.column_start, entry.line_end, entry.column_end,
            entry.severity, entry.rule_id, entry.user_message, entry.summary)
        for entry in JSON3.read(read(json_file, String))
    ]
end

"""
The lines that a diff adds or changes, for each file, as `git diff --unified=0` writes it.
A hunk that only removes lines has no line in the new file, and a file that is removed has
no entry.
"""
function changed_lines(diff::AbstractString)::Dict{String, Vector{UnitRange{Int}}}
    changes = Dict{String, Vector{UnitRange{Int}}}()
    path = nothing
    for line in eachline(IOBuffer(diff))
        if startswith(line, "+++ ")
            name = rstrip(line[5:end], '\t')
            path = startswith(name, "b/") ? String(name[3:end]) : nothing
        elseif !isnothing(path) && startswith(line, "@@")
            hunk = match(HUNK_HEADER, line)
            isnothing(hunk) && continue
            first_line = parse(Int, hunk[1])
            count = isnothing(hunk[2]) ? 1 : parse(Int, hunk[2])
            count == 0 && continue
            last_line = first_line + count - 1
            push!(get!(changes, path, UnitRange{Int}[]), first_line:last_line)
        end
    end
    return changes
end

"""
Whether the finding is on a line that the pull request changed. A finding is on the line
where it starts, even if it goes on in the next lines.
"""
function on_changed_lines(
        finding::Finding, changes::Dict{String, Vector{UnitRange{Int}}})::Bool
    ranges = get(changes, finding.path, UnitRange{Int}[])
    return any(range -> finding.line in range, ranges)
end

"The text of an annotation: the message of the finding, and the synopsis of its rule."
function annotation_text(finding::Finding)::String
    finding.summary == finding.message && return finding.message
    return finding.message * "\n" * finding.summary
end

"""
The workflow command that annotates the finding. GitHub takes the columns for a finding on
one line only, so a finding on several lines has none. The columns of GitHub start at 1,
and a rule that reports a whole line, like `newline-at-file-end`, gives the column 0: the
annotation starts on the first column then, and the end is never before the start.
"""
function annotation(finding::Finding)::String
    position = if finding.end_line == finding.line
        column = max(finding.column, 1)
        end_column = max(finding.end_column, column)
        ["col=$column", "endColumn=$end_column"]
    else
        ["endLine=$(finding.end_line)"]
    end
    properties = [
        "file=$(escape_property(finding.path))", "line=$(finding.line)", position...,
        "title=$(escape_property(finding.rule))"
    ]
    level = annotation_level(finding.severity)
    return "::$level $(join(properties, ","))::$(escape_data(annotation_text(finding)))"
end

"The findings in the order of the annotations: the most severe first, then by position."
function in_report_order(findings::Vector{Finding})::Vector{Finding}
    return sort(findings; by=f -> (f.severity, f.path, f.line, f.column, f.rule))
end

"The findings that get an annotation, which are the first ones of each level."
function annotated(findings::Vector{Finding})::Vector{Finding}
    counts = Dict(level => 0 for level in LEVELS)
    return filter(in_report_order(findings)) do finding
        level = annotation_level(finding.severity)
        counts[level] += 1
        return counts[level] <= MAX_ANNOTATIONS_PER_LEVEL
    end
end

"The noun for a number of findings."
finding_noun(count::Integer)::String = count == 1 ? "finding" : "findings"

"The text of a cell of a Markdown table."
function table_cell(text::AbstractString)::String
    return replace(text, "|" => "\\|", r"\s*\n\s*" => " ")
end

"""
The summary of the job, in Markdown: the findings on the lines of the pull request, and the
number of findings in the changed files that are not on its lines.
"""
function summary_markdown(
        findings::Vector{Finding}, total::Integer, documentation_url::AbstractString
    )::String
    io = IOBuffer()
    println(io, "## JuliaCheck")
    println(io)
    others = total - length(findings)
    if isempty(findings)
        println(io, "No findings on the lines that this pull request changes.")
    else
        count = length(findings)
        println(io, "$count $(finding_noun(count)) on the lines that this pull request ",
                "changes.")
        shown = length(annotated(findings))
        if shown < length(findings)
            println(io)
            println(io, "GitHub shows $MAX_ANNOTATIONS_PER_LEVEL annotations of each level",
                    " at most, so only $shown of them are annotated.")
        end
        println(io)
        println(io, "| Severity | Rule | Location | Message |")
        println(io, "| --- | --- | --- | --- |")
        for finding in in_report_order(findings)
            rule = isempty(documentation_url) ? "`$(finding.rule)`" :
                "[`$(finding.rule)`]($documentation_url/$(finding.rule).md)"
            location = "`$(finding.path):$(finding.line)`"
            println(io, "| $(finding.severity) | $rule | $location | ",
                    "$(table_cell(finding.message)) |")
        end
    end

    if others > 0
        println(io)
        println(io, "$others more $(finding_noun(others)) in the changed files, on lines",
                " that this pull request does not change.")
    end
    return String(take!(io))
end

"The address of the documentation of the rules in the repository, if the job knows it."
function documentation_url(environment::AbstractDict)::String
    server = get(environment, "GITHUB_SERVER_URL", "")
    repository = get(environment, "GITHUB_REPOSITORY", "")
    (isempty(server) || isempty(repository)) && return ""
    return "$server/$repository/blob/main/docs/rules"
end

"Prints the annotations of the findings on the changed lines, and writes the summary."
function main(args::Vector{String})::Nothing
    if length(args) != 2
        println(stderr, "Usage: GitHubAnnotations.jl findings.json changes.diff")
        exit(2)
    end
    json_file, diff_file = args
    root = get(ENV, "GITHUB_WORKSPACE", pwd())
    findings = read_findings(json_file, root)
    changes = changed_lines(read(diff_file, String))
    on_pull_request = filter(f -> on_changed_lines(f, changes), findings)

    foreach(f -> println(annotation(f)), annotated(on_pull_request))
    summary = summary_markdown(on_pull_request, length(findings), documentation_url(ENV))

    if haskey(ENV, "GITHUB_STEP_SUMMARY")
        open(io -> print(io, summary), ENV["GITHUB_STEP_SUMMARY"], "a")
    else
        print(stderr, summary)
    end
    return nothing
end

end # module GitHubAnnotations

if abspath(PROGRAM_FILE) == @__FILE__
    GitHubAnnotations.main(ARGS)
end
