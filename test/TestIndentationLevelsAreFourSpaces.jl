#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files: the indentations are built from spaces, tabs and other white space, which
a test file with indented lines could not show clearly.
=#
@testitem "IndentationLevelsAreFourSpaces.jl" begin
    using JuliaCheck: Analysis, IndentationHelpers
    using JuliaSyntax: SourceFile
    using .Analysis.IndentationLevelsAreFourSpaces: Check
    using .IndentationHelpers: indentation_width

    "The violations of the rule in `code`."
    function violations_of(code)
        source = SourceFile(code; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.Check[Check()])
    end

    "The numbers of the lines of `code` that the rule reports, in order."
    lines_of(code) = sort([v.linepos[1] for v in violations_of(code)])

    """
    The indentations of `indentations` that are reported when each of them indents a line
    of code, in one source whose lines end with `eol`.
    """
    function reported(indentations; eol="\n")
        lines = ["$(indentation)x = 1$eol" for indentation in indentations]
        violations = violations_of("begin$eol" * join(lines) * "end$eol")
        # The first line of the source is `begin`, so the indentation of line n is n-1.
        return sort([indentations[v.linepos[1] - 1] for v in violations])
    end

    "The line terminators that a source can have."
    eols = ("\n", "\r\n")

    @testset "the rule" begin
        @test Analysis.id(Check()) == "indentation-levels-are-four-spaces"
        @test Analysis.severity(Check()) == 7
        @test Analysis.synopsis(Check()) == "Indentation should be a multiple of four spaces"
    end

    @testset "spaces" begin
        for eol in eols
            @test reported(["", "    ", "        "]; eol) == []
            wrong = [" ", "  ", "   ", "     ", "      "]
            @test reported(wrong; eol) == sort(wrong)
        end
    end

    @testset "a tab counts for four spaces" begin
        for eol in eols
            @test reported(["\t", "\t\t", "\t\t\t"]; eol) == []
            @test reported(["    \t", "\t    ", "  \t  ", "\t  \t  "]; eol) == []
            wrong = ["\t ", " \t", "  \t", "\t \t"]
            @test reported(wrong; eol) == sort(wrong)
        end
    end

    @testset "a tab counts like in `indentation_width`" begin
        indentations = unique([
            " "^before * "\t"^tabs * " "^after for before in 0:5, tabs in 0:2, after in 0:5
        ])
        expected = [i for i in indentations if rem(indentation_width(i), 4) != 0]
        @test !isempty(expected)
        @test reported(indentations) == sort(expected)
    end

    @testset "other white space counts for one column" begin
        for eol in eols
            # A no-break space (2 bytes), an ideographic space (3 bytes) and a form feed.
            single = ["\u00a0", "\u3000", "\f", "\u00a0 ", " \u3000", "\u00a0\u3000\f"]
            @test reported(single; eol) == sort(single)
            mixed = ["\t\u00a0", "\u00a0\t", "\u00a0  ", "\t\u3000 "]
            @test reported(mixed; eol) == sort(mixed)
            four = [
                "\u00a0\u00a0\u00a0\u00a0", "\u3000\u3000\u3000\u3000", "   \u00a0",
                "\u00a0\u3000 \f", "\t\u00a0\u00a0\u00a0\u00a0",
                "\u00a0\t\u00a0\u00a0\u00a0",
            ]
            @test reported(four; eol) == []
        end
    end

    @testset "the range is the indentation, in bytes" begin
        for eol in eols
            # A character of several bytes ends the indentation, starts it or fills it.
            multibyte = [
                "\u00a0  ", "  \u00a0", "\u3000", " \u3000 ", "\u00a0\u3000", "\t\u00a0",
            ]
            for indentation in multibyte
                code = "begin$eol$(indentation)x = 1$(eol)end$eol"
                violation = only(violations_of(code))
                @test violation.linepos == (2, 1)
                @test code[violation.bufferrange] == indentation
            end
        end
    end

    @testset "a line with white space only has no indentation" begin
        for eol in eols
            for blank in ["  ", "   ", "     ", " \t", "\u00a0", "\u3000", "\f"]
                before = "begin$eol    x = 1$eol$blank$eol    y = 2$(eol)end$eol"
                @test lines_of(before) == []
                # At the end of the file, with or without a line terminator.
                @test lines_of("begin$eol    x = 1$(eol)end$eol$blank") == []
                @test lines_of("begin$eol    x = 1$(eol)end$eol$blank$eol") == []
                # Several of them in a row.
                @test lines_of("begin$eol$blank$eol$blank$eol    x = 1$(eol)end$eol") == []
            end
            # The lines around them are still checked.
            @test lines_of("begin$eol  $eol  x = 1$(eol)end$eol") == [3]
            @test lines_of("begin$eol   $eol  # comment$eol    x = 1$(eol)end$eol") == [3]
            @test lines_of("begin$eol  x = 1$eol  $eol    y = 2$(eol)end$eol") == [2]
        end
    end

    @testset "white space before the line break is not indentation" begin
        for eol in eols
            for trailing in [" ", "\t", "\f", "\u00a0", " \t", "\t "]
                good = "begin$eol    x = 1$trailing$eol    y = 2$trailing$(eol)end$eol"
                @test lines_of(good) == []
                bad = "begin$eol    x = 1$trailing$eol  y = 2$trailing$(eol)end$eol"
                @test lines_of(bad) == [3]
            end
            # A comment line is indentation too.
            @test lines_of("begin$eol    x = 1\f$eol  # comment$(eol)end$eol") == [3]
        end
    end
end
