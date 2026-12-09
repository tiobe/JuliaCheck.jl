#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files. The reason for this is to more easily insert non-standard line endings and
prevent these from being auto-converted out by e.g. Git or VSCode.

The line endings of this file itself should always be LF, see .gitattributes
=#
@testitem "LineLengthLimit.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.LineLengthLimit: Check
    using .JuliaCheck.LineHelpers: each_source_line

    "A comment of `n` characters."
    comment(n) = "#" * "-"^(n - 1)

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.Check[Check()])
    end
    positions(text) = [v.linepos for v in violations(text)]

    @testset "line terminators do not count" begin
        for eol in ("\n", "\r\n")
            @test isempty(violations(comment(92) * eol))
            @test positions(comment(93) * eol) == [(1, 93)]
            text = comment(10) * eol * comment(93) * eol * comment(10) * eol
            @test positions(text) == [(2, 93)]
        end
    end

    @testset "the last line may lack a line terminator" begin
        @test isempty(violations(comment(10) * "\n" * comment(92)))
        @test positions(comment(10) * "\n" * comment(93)) == [(2, 93)]
    end

    @testset "empty input" begin
        @test isempty(violations(""))
        @test isempty(violations("\n\n"))
    end

    @testset "characters are counted, not bytes" begin
        @test isempty(violations("# " * "é"^90 * "\n"))
        @test positions("# " * "é"^91 * "\n") == [(1, 93)]
    end

    @testset "the violation covers exactly the part that exceeds the limit" begin
        text = comment(10) * "\n" * "# " * "é"^95 * "\r\n" * comment(5) * "\n"
        violation = only(violations(text))
        @test violation.linepos == (2, 93)
        # The range is in bytes, as everywhere in JuliaCheck: it ends on the last byte of
        # the last character, so slice the bytes rather than index the string.
        excess = String(codeunits(text)[violation.bufferrange])
        @test excess == "é"^5  # Without the line terminator.
        @test violation.msg == "Line is 97 characters long, the limit is 92."
    end

    @testset "each_source_line" begin
        function lines(text)
            return [(nr, String(line)) for (nr, line) in each_source_line(SourceFile(text))]
        end
        @test lines("a\nbb\r\nccc") == [(1, "a"), (2, "bb"), (3, "ccc")]
        @test lines("a\n") == [(1, "a")]
        @test lines("a\n\n") == [(1, "a"), (2, "")]
        @test lines("") == [(1, "")]
    end
end
