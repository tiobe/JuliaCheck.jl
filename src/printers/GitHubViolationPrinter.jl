"""
Reports the findings as GitHub annotations: a workflow command (`::error`, `::warning` or
`::notice`) for each finding, which GitHub shows on the line of the finding, in the "Files
changed" tab of a pull request and in the log of the job. In a GitHub job it also appends a
table of all the findings to the summary of the job, `GITHUB_STEP_SUMMARY`.

GitHub shows at most 10 annotations of each level per step, and drops the others without a
word. The severity of a rule goes from 1 (most severe) to 9: 1 to 3 is reported as an error,
4 to 6 as a warning and 7 to 9 as a notice, so that the most severe findings come first
within their level, and the summary says how many findings are left out of the annotations.

The paths of the findings are relative to `GITHUB_WORKSPACE`, or to the current folder.
"""
module GitHubViolationPrinter

using ...Analysis: Violation, severity, id, synopsis
using ...DiffHelpers: repository_path
using JuliaSyntax: filename
using ..Output

struct ViolationPrinter <: Output.AbstractViolationPrinter end
Output.shorthand(::ViolationPrinter) = "gh"
Output.requiresfile(::ViolationPrinter) = false

"The most annotations of one level that GitHub shows for a step."
const MAX_ANNOTATIONS_PER_LEVEL = 10

"The levels of the annotations, from the most to the least severe."
const LEVELS = ("error", "warning", "notice")

"The highest severity that is reported as an error."
const MAX_ERROR_SEVERITY = 3

"The highest severity that is reported as a warning."
const MAX_WARNING_SEVERITY = 6

"Where the pages of the rules are, for the release of the JuliaCheck that runs."
function documentation_url()::String
    release = "v$(pkgversion(@__MODULE__))"
    return "https://github.com/tiobe/JuliaCheck.jl/blob/$release/docs/rules"
end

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

"The finding of a violation, with its path relative to `root`."
function finding(violation::Violation, root::AbstractString)::Finding
    append_period(s::String) = endswith(s, ".") ? s : s * "."
    end_line, end_column = Output.end_position(violation)
    return Finding(
        repository_path(filename(violation.sourcefile), root),
        violation.linepos[1], violation.linepos[2], end_line, end_column,
        severity(violation.check), id(violation.check), append_period(violation.msg),
        append_period(synopsis(violation.check)))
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
The summary of the job, in Markdown: the table of the findings. With a diff, `left_out` is
the number of findings in the checked files that are not on its lines, and without one it is
`nothing`.
"""
function summary_markdown(
        findings::Vector{Finding}, left_out::Union{Int, Nothing}
    )::String
    io = IOBuffer()
    println(io, "## JuliaCheck")
    println(io)
    url = documentation_url()
    scope = isnothing(left_out) ? "" : " on the lines that this pull request changes"
    if isempty(findings)
        println(io, "No findings$scope.")
    else
        count = length(findings)
        println(io, "$count $(finding_noun(count))$scope.")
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
            rule = "[`$(finding.rule)`]($url/$(finding.rule).md)"
            location = "`$(finding.path):$(finding.line)`"
            println(io, "| $(finding.severity) | $rule | $location | ",
                    "$(table_cell(finding.message)) |")
        end
    end

    if !isnothing(left_out) && left_out > 0
        println(io)
        println(io, "$left_out more $(finding_noun(left_out)) in the changed files, on",
                " lines that this pull request does not change.")
    end
    return String(take!(io))
end

function Output.print_violations(
    this::ViolationPrinter, outputfile::String, violations::Vector{Violation},
    left_out::Union{Int, Nothing}
)::Nothing
    root = get(ENV, "GITHUB_WORKSPACE", pwd())
    findings = Finding[finding(violation, root) for violation in violations]
    commands = join((annotation(f) * "\n" for f in annotated(findings)))
    if isempty(outputfile)
        # A command has to start a line.
        print("\n", commands)
    else
        write(outputfile, commands)
    end

    if haskey(ENV, "GITHUB_STEP_SUMMARY")
        summary = summary_markdown(findings, left_out)
        open(io -> print(io, summary), ENV["GITHUB_STEP_SUMMARY"], "a")
    end
    return nothing
end

function Output.print_violations(
    this::ViolationPrinter, outputfile::String, violations::Vector{Violation}
)::Nothing
    return Output.print_violations(this, outputfile, violations, nothing)
end

end # module GitHubViolationPrinter
