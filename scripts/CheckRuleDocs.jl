"""
Checks the documentation pages of the rules, `docs/rules/<rule-id>.md`.

- Every rule has a page, and every page belongs to a rule.
- The README lists every rule with a link to its page.
- The page starts with the title and the synopsis of its rule.
- The code of each example is verified by running the rule on it: a block that follows
  `**Bad style:**` must be reported by the rule, a block that follows `**Good style:**` must
  not. A label that has `<!-- unverified -->` after it opts its block out, for code that a
  Markdown page cannot show faithfully, like a missing newline at the end of a file. A label
  with `<!-- options: name=value -->` runs the rule with these options, the way they are
  written after the rule id of `--enable`, for a rule that does nothing without them.

Usage: `julia --project scripts/CheckRuleDocs.jl [rule-id ...]`. It prints the problems it
finds and exits with an error if there are any.
"""
module CheckRuleDocs

using InteractiveUtils: subtypes
using JuliaCheck
using JuliaCheck: Analysis

export main

"The line of the page of a rule that starts with its synopsis."
const SYNOPSIS_LINE = 3

"The root folder of the repository."
const ROOT = dirname(@__DIR__)

"The folder of the documentation pages of the rules."
const DOCS_DIR = joinpath(ROOT, "docs", "rules")

"The start of the line before an example that the rule must report."
const BAD_LABEL = "**Bad style:**"

"The start of the line before an example that the rule must not report."
const GOOD_LABEL = "**Good style:**"

"The mark, on the line of a label, of an example that is not verified."
const UNVERIFIED = "<!-- unverified -->"

"The mark, on the line of a label, that gives the file name of the example."
const FILE_NAME = r"<!-- file: (\S+) -->"

"The mark, on the line of a label, that gives the options to run the rule with."
const OPTIONS = r"<!-- options: (.+?) -->"

struct Example
    expect_report::Bool
    verified::Bool
    file_name::String
    options::String
    code::String
    line::Int
end

"The rule ids and their synopses, as given by the rules themselves."
function rule_synopses()::Dict{String, String}
    checks = [check() for check in subtypes(Analysis.AbstractCheck)]
    return Dict(Analysis.id(c) => Analysis.synopsis(c) for c in checks)
end

"The code blocks that follow a bad style or a good style label in a page."
function examples(markdown::AbstractString)::Vector{Example}
    found = Example[]
    label = nothing
    code = nothing
    for (number, line) in enumerate(split(markdown, '\n'))
        if isnothing(code)
            if startswith(line, BAD_LABEL) || startswith(line, GOOD_LABEL)
                file_name = something(match(FILE_NAME, line), ["example.jl"])[1]
                options = something(match(OPTIONS, line), [""])[1]
                is_bad = startswith(line, BAD_LABEL)
                label = (is_bad, !occursin(UNVERIFIED, line), file_name, options)
            elseif startswith(line, "```julia") && !isnothing(label)
                code = (number, String[])
            end
        elseif startswith(line, "```")
            text = join(code[2], "\n") * "\n"
            push!(found, Example(label[1], label[2], label[3], label[4], text, code[1]))
            code = nothing
        else
            push!(code[2], line)
        end
    end
    return found
end

"""
The number of violations of the rule `id` that JuliaCheck reports in `code`, with the
`options` of the rule, if there are any.
"""
function count_violations(id::String, file_name::String, options::String, code::String)::Int
    return mktempdir() do dir
        file = joinpath(dir, file_name)
        write(file, code)
        output = joinpath(dir, "output.txt")
        open(output, "w") do io
            redirect_stdout(io) do
                rule = isempty(options) ? id : "$id:$options"
                JuliaCheck.main(["--no-config", "--enable", rule, "--", file])
            end
        end
        return count("Rule: $id.", read(output, String))
    end
end

function _check_example(id::String, example::Example)::Vector{String}
    where_ = "$id.md:$(example.line)"
    violations = try
        count_violations(id, example.file_name, example.options, example.code)
    catch err
        return ["$where_: JuliaCheck failed on the example: $(sprint(showerror, err))"]
    end
    if example.expect_report && violations == 0
        return ["$where_: the bad style example is not reported"]
    elseif !example.expect_report && violations > 0
        return ["$where_: the good style example is reported $violations times"]
    end
    return String[]
end

function _check_page(id::String, synopsis::String, readme::String)::Vector{String}
    problems = String[]
    path = joinpath(DOCS_DIR, "$id.md")
    if !isfile(path)
        return ["$id: there is no page, docs/rules/$id.md"]
    end
    # A checkout on Windows can turn the line endings of a page into CRLF.
    page = replace(read(path, String), "\r\n" => "\n")
    lines = split(page, '\n')
    if first(lines) != "# `$id`"
        push!(problems, "$id.md: the first line must be \"# `$id`\"")
    end

    if length(lines) < SYNOPSIS_LINE || !startswith(lines[SYNOPSIS_LINE], synopsis)
        push!(problems, "$id.md: the third line must start with the synopsis: $synopsis")
    end

    if !occursin("[`$id`](docs/rules/$id.md)", readme)
        push!(problems, "README.md: the rule $id has no link to docs/rules/$id.md")
    end
    found = examples(page)
    if !any(e -> e.expect_report, found) || !any(e -> !e.expect_report, found)
        push!(problems, "$id.md: needs a bad style and a good style example")
    end

    for example in found
        example.verified && append!(problems, _check_example(id, example))
    end
    return problems
end

"The problems found in the pages of `rules` (all rules if empty)."
function check_docs(rules::Vector{String}=String[])::Vector{String}
    synopses = rule_synopses()
    readme = read(joinpath(ROOT, "README.md"), String)
    selected = isempty(rules) ? sort!(collect(keys(synopses))) : rules
    of_pages = map(id -> _check_page(id, synopses[id], readme), selected)
    problems = reduce(vcat, of_pages; init=String[])
    if !isempty(rules)
        return problems
    end

    orphans = String[
        "$file: there is no rule with this id"
        for file in readdir(DOCS_DIR)
        if endswith(file, ".md") && !haskey(synopses, chopsuffix(file, ".md"))
    ]
    return vcat(problems, orphans)
end

function main(args::Vector{String})::Nothing
    problems = check_docs(args)
    foreach(println, problems)
    if !isempty(problems)
        error("$(length(problems)) problems in the rule documentation")
    end
    println("The documentation of the rules is consistent.")
    return nothing
end

end # module CheckRuleDocs

if abspath(PROGRAM_FILE) == @__FILE__
    CheckRuleDocs.main(ARGS)
end
