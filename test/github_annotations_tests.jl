using TestItems: @testitem

@testitem "GitHub annotations: the workflow command of a finding" begin
    using JuliaCheck.Output.GitHubViolationPrinter: Finding, annotation, annotation_level, escape_data,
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
    using JuliaCheck.DiffHelpers: changed_lines, is_on_changed_lines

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

    @test is_on_changed_lines("src/a.jl", 4, changes)
    @test is_on_changed_lines("src/a.jl", 5, changes)
    @test !is_on_changed_lines("src/a.jl", 6, changes)
    @test is_on_changed_lines("src/a.jl", 12, changes)
    @test !is_on_changed_lines("src/a.jl", 22, changes)
    @test is_on_changed_lines("checks/new.jl", 3, changes)
    @test !is_on_changed_lines("gone.jl", 1, changes)
    @test !is_on_changed_lines("src/other.jl", 4, changes)
end

@testitem "GitHub annotations: the findings that GitHub shows" begin
    using JuliaCheck
    using JuliaCheck.Output.GitHubViolationPrinter: Finding, annotated, annotation_level, in_report_order, summary_markdown

    finding(line, severity) = Finding("src/a.jl", line, 1, line, 2, severity, "r", "m", "s")
    # 12 notices, 11 warnings and 2 errors: GitHub shows 10 annotations of each level.
    findings = [finding(line, 9) for line in 1:12]
    append!(findings, [finding(line, 4 + line % 3) for line in 13:23])
    append!(findings, [finding(24, 1), finding(25, 3)])
    shown = annotated(findings)
    levels = [annotation_level(f.severity) for f in shown]
    @test count(==("error"), levels) == 2
    @test count(==("warning"), levels) == 10
    @test count(==("notice"), levels) == 10

    # The most severe come first, so that they are the ones that GitHub keeps.
    @test [f.severity for f in in_report_order(findings)] ==
        sort([f.severity for f in findings])
    warnings = filter(f -> 4 <= f.severity <= 6, in_report_order(findings))
    @test all(f -> f in shown, warnings[1:10])
    @test !(warnings[end] in shown)

    summary = summary_markdown(findings, 75)
    @test occursin("25 findings on the lines that this pull request changes", summary)
    @test occursin("only 22 of them are annotated", summary)
    @test occursin("75 more findings in the changed files", summary)
    release = "v$(pkgversion(JuliaCheck))"
    url = "https://github.com/tiobe/JuliaCheck.jl/blob/$release/docs/rules/r.md"
    @test occursin("| 1 | [`r`]($url) | `src/a.jl:24` | m |", summary)

    # Without findings there is no table, and without a diff nothing is said about one.
    @test occursin("No findings on the lines", summary_markdown(Finding[], 0))
    @test !occursin("in the changed files", summary_markdown(Finding[], 0))
    @test occursin("4 more findings in the changed files", summary_markdown(Finding[], 4))
    @test occursin("1 more finding in", summary_markdown(Finding[], 1))
    @test occursin("No findings.", summary_markdown(Finding[], nothing))
    @test !occursin("pull request", summary_markdown([finding(1, 9)], nothing))

    # A message does not break the table.
    odd = Finding("src/a.jl", 1, 1, 1, 2, 9, "r", "a | b\nc", "s")
    @test occursin("| a \\| b c |", summary_markdown([odd], 0))
end

@testitem "GitHub annotations: from the files to the annotations" begin
    using JuliaCheck

    mktempdir() do root
        # Three findings, on the lines 1, 2 and 3 of the file.
        file = joinpath(root, "src", "example.jl")
        mkpath(dirname(file))
        write(file, "é = 1\nü = 2\nö = 3\n")
        # The pull request changes the lines 2 and 3.
        diff_file = joinpath(root, "changes.diff")
        write(diff_file,
              "--- a/src/example.jl\n+++ b/src/example.jl\n@@ -2 +2,2 @@\n+x\n+y\n")
        summary_file = joinpath(root, "summary.md")
        arguments = [file, "--no-config", "--enable", "avoid-non-ascii-characters",
                     "--output", "gh"]

        "The workflow commands that JuliaCheck prints with these arguments."
        function commands(args)
            return withenv("GITHUB_WORKSPACE" => root,
                           "GITHUB_STEP_SUMMARY" => summary_file) do
                mktemp() do path, io
                    redirect_stdout(() -> JuliaCheck.main(args), io)
                    close(io)
                    return filter(startswith("::"), readlines(path))
                end
            end
        end

        found = commands([arguments; "--diff"; diff_file])
        @test length(found) == 2
        expected = "::notice file=src/example.jl,line=2,col=1,endColumn=2,"
        @test startswith(found[1], expected * "title=avoid-non-ascii-characters::")
        @test startswith(found[2], "::notice file=src/example.jl,line=3,")
        summary = read(summary_file, String)
        @test occursin("2 findings on the lines that this pull request changes", summary)
        @test occursin("1 more finding in the changed files", summary)

        @test length(commands(arguments)) == 3

        output = joinpath(root, "commands.txt")
        @test isempty(commands([arguments; "--outputfile"; output]))
        @test length(readlines(output)) == 3
    end
end

@testitem "GitHub annotations: the rules that report the column 0" begin
    using JuliaCheck: Analysis
    using JuliaCheck.Output.GitHubViolationPrinter: annotation, finding
    using JuliaSyntax: SourceFile
    using .Analysis.ConsistentLineEndings
    using .Analysis.NewlineAtFileEnd

    "The workflow commands for what the check finds in the text."
    function commands(text, check)
        source = SourceFile(text; filename="a.jl")
        violations = Analysis.run_analysis(source, Analysis.AbstractCheck[check])
        return [annotation(finding(violation, pwd())) for violation in violations]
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
