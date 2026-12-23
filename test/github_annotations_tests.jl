using TestItems: @testitem

@testitem "GitHub annotations: the workflow command of a finding" begin
    include(joinpath(dirname(@__DIR__), "scripts", "GitHubAnnotations.jl"))
    using .GitHubAnnotations: Finding, annotation, annotation_level, escape_data,
        escape_property

    # The severity 1 is the most severe: 1 to 3 is an error, 4 to 6 a warning, 7 to 9 a
    # notice.
    @test [annotation_level(severity) for severity in 1:9] ==
        [fill("error", 3); fill("warning", 3); fill("notice", 3)]

    # `%` and the line terminators have a meaning in a message, and `:` and `,` in a
    # property too.
    @test escape_data("100% of\r\nlines: a, b") == "100%25 of%0D%0Alines: a, b"
    @test escape_property("a:b,c%\n") == "a%3Ab%2Cc%25%0A"

    # A finding on one line has its columns, and the synopsis of the rule follows the
    # message.
    finding = Finding("src/a.jl", 7, 3, 7, 9, 5, "some-rule", "The message.", "The aim.")
    @test annotation(finding) ==
        "::warning file=src/a.jl,line=7,col=3,endColumn=9,title=some-rule::" *
        "The message.%0AThe aim."

    # GitHub takes the columns for one line only: a finding on several lines has none.
    finding = Finding("src/a.jl", 7, 3, 9, 4, 2, "some-rule", "The message.", "A synopsis.")
    @test annotation(finding) ==
        "::error file=src/a.jl,line=7,endLine=9,title=some-rule::The message.%0AA synopsis."

    # The columns of GitHub start at 1: a rule that reports a whole line gives the column 0,
    # and the end is never before the start.
    finding = Finding("src/a.jl", 2, 0, 2, 6, 7, "line-rule", "The message.", "The aim.")
    @test annotation(finding) ==
        "::notice file=src/a.jl,line=2,col=1,endColumn=6,title=line-rule::" *
        "The message.%0AThe aim."
    finding = Finding("src/a.jl", 2, 0, 2, 0, 7, "line-rule", "The message.", "The aim.")
    @test annotation(finding) ==
        "::notice file=src/a.jl,line=2,col=1,endColumn=1,title=line-rule::" *
        "The message.%0AThe aim."

    # The synopsis is left out if it is the message, and what has a meaning is escaped.
    finding = Finding("my,dir/a:b.jl", 1, 1, 1, 2, 9, "r", "50%: done", "50%: done")
    @test annotation(finding) ==
        "::notice file=my%2Cdir/a%3Ab.jl,line=1,col=1,endColumn=2,title=r::50%25: done"
end

@testitem "GitHub annotations: the lines that a pull request changes" begin
    include(joinpath(dirname(@__DIR__), "scripts", "GitHubAnnotations.jl"))
    using .GitHubAnnotations: Finding, changed_lines, on_changed_lines

    diff = """
        diff --git a/src/a.jl b/src/a.jl
        index 1111111..2222222 100644
        --- a/src/a.jl
        +++ b/src/a.jl
        @@ -3,0 +4,2 @@ function f()
        +x = 1
        +y = 2
        @@ -10 +12 @@ end
        -old
        +new
        @@ -20,3 +22,0 @@ end
        -gone
        -gone
        -gone
        diff --git a/gone.jl b/gone.jl
        deleted file mode 100644
        --- a/gone.jl
        +++ /dev/null
        @@ -1,2 +0,0 @@
        -a
        -b
        diff --git a/checks/new.jl b/checks/new.jl
        new file mode 100644
        --- /dev/null
        +++ b/checks/new.jl
        @@ -0,0 +1,3 @@
        +a
        +b
        +c
        """
    changes = changed_lines(diff)
    # The hunk that only removes lines, and the file that is removed, have no lines.
    @test changes == Dict("src/a.jl" => [4:5, 12:12], "checks/new.jl" => [1:3])
    @test isempty(changed_lines(""))

    finding(path, line) = Finding(path, line, 1, line, 2, 9, "r", "m", "s")
    @test on_changed_lines(finding("src/a.jl", 4), changes)
    @test on_changed_lines(finding("src/a.jl", 5), changes)
    @test !on_changed_lines(finding("src/a.jl", 6), changes)
    @test on_changed_lines(finding("src/a.jl", 12), changes)
    @test !on_changed_lines(finding("src/a.jl", 22), changes)
    @test on_changed_lines(finding("checks/new.jl", 3), changes)
    @test !on_changed_lines(finding("gone.jl", 1), changes)
    @test !on_changed_lines(finding("src/other.jl", 4), changes)

    # A finding that starts on a line that the pull request changed is a finding on it, even
    # if it goes on in the next lines.
    long = Finding("src/a.jl", 5, 1, 9, 4, 3, "r", "m", "s")
    @test on_changed_lines(long, changes)
    before = Finding("src/a.jl", 2, 1, 5, 4, 3, "r", "m", "s")
    @test !on_changed_lines(before, changes)
end

@testitem "GitHub annotations: the findings that GitHub shows" begin
    include(joinpath(dirname(@__DIR__), "scripts", "GitHubAnnotations.jl"))
    using .GitHubAnnotations: Finding, annotated, in_report_order, summary_markdown

    finding(line, severity) = Finding("src/a.jl", line, 1, line, 2, severity, "r", "m", "s")
    # 12 notices, 11 warnings and 2 errors: GitHub shows 10 annotations of each level.
    findings = [finding(line, 9) for line in 1:12]
    append!(findings, [finding(line, 4 + line % 3) for line in 13:23])
    append!(findings, [finding(24, 1), finding(25, 3)])
    shown = annotated(findings)
    levels = [GitHubAnnotations.annotation_level(f.severity) for f in shown]
    @test count(==("error"), levels) == 2
    @test count(==("warning"), levels) == 10
    @test count(==("notice"), levels) == 10

    # The most severe come first, so that they are the ones that GitHub keeps.
    @test [f.severity for f in in_report_order(findings)] ==
        sort([f.severity for f in findings])
    warnings = filter(f -> 4 <= f.severity <= 6, in_report_order(findings))
    @test all(f -> f in shown, warnings[1:10])
    @test !(warnings[end] in shown)

    summary = summary_markdown(findings, 100, "https://example.org/docs")
    @test occursin("25 findings on the lines that this pull request changes", summary)
    @test occursin("only 22 of them are annotated", summary)
    @test occursin("75 more findings in the changed files", summary)
    row = "| 1 | [`r`](https://example.org/docs/r.md) | `src/a.jl:24` | m |"
    @test occursin(row, summary)

    # Without findings there is no table, and without a documentation address no link.
    @test occursin("No findings on the lines", summary_markdown(Finding[], 0, ""))
    @test !occursin("in the changed files", summary_markdown(Finding[], 0, ""))
    @test occursin("4 more findings in the changed files",
                   summary_markdown(Finding[], 4, ""))
    @test occursin("1 more finding in", summary_markdown(Finding[], 1, ""))
    @test occursin("| 9 | `r` |", summary_markdown([finding(1, 9)], 1, ""))

    # A message does not break the table.
    odd = Finding("src/a.jl", 1, 1, 1, 2, 9, "r", "a | b\nc", "s")
    @test occursin("| a \\| b c |", summary_markdown([odd], 1, ""))
end

@testitem "GitHub annotations: from the findings of JuliaCheck to the annotations" begin
    include(joinpath(dirname(@__DIR__), "scripts", "GitHubAnnotations.jl"))
    using JuliaCheck: Analysis, Output
    using JuliaSyntax: SourceFile
    using .Analysis.AvoidNonAsciiCharacters

    mktempdir() do root
        # Three findings, on the lines 1, 2 and 3 of the file.
        file = joinpath(root, "src", "example.jl")
        mkpath(dirname(file))
        write(file, "é = 1\nü = 2\nö = 3\n")
        source = SourceFile(read(file, String); filename=file)
        violations = Analysis.run_analysis(
            source, Analysis.AbstractCheck[AvoidNonAsciiCharacters.Check()])
        findings_file = joinpath(root, "findings.json")
        printer = Output.select_violation_printer("json")
        Output.print_violations(printer, findings_file, violations)

        findings = GitHubAnnotations.read_findings(findings_file, root)
        @test [f.path for f in findings] == fill("src/example.jl", 3)
        @test [(f.line, f.column, f.end_column) for f in findings] ==
            [(1, 1, 2), (2, 1, 2), (3, 1, 2)]
        @test all(f -> f.rule == "avoid-non-ascii-characters", findings)

        # The pull request changes the lines 2 and 3.
        diff_file = joinpath(root, "changes.diff")
        write(diff_file,
              "--- a/src/example.jl\n+++ b/src/example.jl\n@@ -2 +2,2 @@\n+x\n+y\n")
        summary_file = joinpath(root, "summary.md")
        printed = withenv("GITHUB_WORKSPACE" => root, "GITHUB_STEP_SUMMARY" => summary_file,
                          "GITHUB_SERVER_URL" => nothing, "GITHUB_REPOSITORY" => nothing) do
            mktemp() do path, io
                redirect_stdout(io) do
                    GitHubAnnotations.main([findings_file, diff_file])
                end
                close(io)
                return read(path, String)
            end
        end
        commands = split(strip(printed), '\n')
        @test length(commands) == 2
        expected = "::notice file=src/example.jl,line=2,col=1,endColumn=2,"
        @test startswith(commands[1], expected * "title=avoid-non-ascii-characters::")
        @test startswith(commands[2], "::notice file=src/example.jl,line=3,")
        summary = read(summary_file, String)
        @test occursin("2 findings on the lines that this pull request changes", summary)
        @test occursin("1 more finding in the changed files", summary)

        # JuliaCheck writes an empty list if there are no findings.
        write(findings_file, "[]")
        @test isempty(GitHubAnnotations.read_findings(findings_file, root))
    end
end

@testitem "GitHub annotations: the rules that report the column 0" begin
    include(joinpath(dirname(@__DIR__), "scripts", "GitHubAnnotations.jl"))
    using JuliaCheck: Analysis, Output
    using JuliaSyntax: SourceFile
    using .Analysis.ConsistentLineEndings
    using .Analysis.NewlineAtFileEnd

    "The workflow commands for what the check finds in the text, through the JSON file."
    function commands(text, check)
        return mktempdir() do root
            source = SourceFile(text; filename=joinpath(root, "a.jl"))
            violations = Analysis.run_analysis(source, Analysis.AbstractCheck[check])
            file = joinpath(root, "findings.json")
            printer = Output.select_violation_printer("json")
            Output.print_violations(printer, file, violations)
            findings = GitHubAnnotations.read_findings(file, root)
            return [GitHubAnnotations.annotation(finding) for finding in findings]
        end
    end

    # The last line, which has no newline, is a whole line of 5 characters.
    found = commands("x = 1\ny = 2", NewlineAtFileEnd.Check())
    @test length(found) == 1
    expected = "::notice file=a.jl,line=2,col=1,endColumn=6,"
    @test startswith(found[1], expected * "title=newline-at-file-end::")

    # The line that ends with LF in a file of CRLF lines is the empty line 2.
    found = commands("a = 1\r\n\nb = 2\r\n", ConsistentLineEndings.Check())
    @test length(found) == 1
    expected = "::notice file=a.jl,line=2,col=1,endColumn=2,"
    @test startswith(found[1], expected * "title=consistent-line-endings::")
end
