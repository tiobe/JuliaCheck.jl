#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files: the indentations are built from spaces and tabs, which a test file with
indented lines could not show clearly.
=#
@testitem "IndentationLevelsAreFourSpaces.jl" begin
    using JuliaCheck: Analysis, IndentationHelpers
    using JuliaSyntax: SourceFile
    using .Analysis.IndentationLevelsAreFourSpaces: Check
    using .IndentationHelpers: indentation_width

    """
    The indentations of `indentations` that are reported when each of them indents a line
    of code, in one source.
    """
    function reported(indentations)
        lines = ["$(indentation)x = 1\n" for indentation in indentations]
        source = SourceFile("begin\n" * join(lines) * "end\n"; filename="test_file.jl")
        violations = Analysis.run_analysis(source, Analysis.Check[Check()])
        # The first line of the source is `begin`, so the indentation of line n is n-1.
        return sort([indentations[v.linepos[1] - 1] for v in violations])
    end

    @testset "the rule" begin
        @test Analysis.id(Check()) == "indentation-levels-are-four-spaces"
        @test Analysis.severity(Check()) == 7
        @test Analysis.synopsis(Check()) == "Indentation should be a multiple of four spaces"
    end

    @testset "spaces" begin
        @test reported(["", "    ", "        "]) == []
        @test reported([" ", "  ", "   ", "     ", "      "]) == sort([" ", "  ", "   ", "     ", "      "])
    end

    @testset "a tab counts for four spaces" begin
        @test reported(["\t", "\t\t", "\t\t\t"]) == []
        @test reported(["    \t", "\t    ", "  \t  ", "\t  \t  "]) == []
        @test reported(["\t ", " \t", "  \t", "\t \t"]) == sort(["\t ", " \t", "  \t", "\t \t"])
    end

    @testset "a tab counts like in `indentation_width`" begin
        indentations = unique([
            " "^before * "\t"^tabs * " "^after for before in 0:5, tabs in 0:2, after in 0:5
        ])
        expected = [i for i in indentations if rem(indentation_width(i), 4) != 0]
        @test !isempty(expected)
        @test reported(indentations) == sort(expected)
    end
end
