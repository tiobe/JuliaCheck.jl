#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files. That makes it easy to check exact positions and ranges after characters
that take more than one byte, and to insert both kinds of line terminator, which Git or
VSCode would convert.
=#
@testitem "OmitTrailingWhiteSpace.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.OmitTrailingWhiteSpace: Check

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.Check[Check()])
    end
    positions(text) = [v.linepos for v in violations(text)]
    # The ranges end on a space, so the text can be indexed with them.
    covered(text) = [text[v.bufferrange] for v in violations(text)]

    @testset "nothing to report" begin
        @test isempty(violations(""))
        @test isempty(violations("x = 1\n"))
        @test isempty(violations("x = 1\r\ny = 2\r\n"))
        @test isempty(violations("x = f(1, 2)\n"))
        # Spaces that are not at the end of a line.
        @test isempty(violations("x  =   1\n   y = 2\n"))
    end

    @testset "the position is the first of the spaces" begin
        for eol in ("\n", "\r\n")
            @test positions("x = 1  " * eol * "y = 2" * eol) == [(1, 6)]
            @test positions("x = 1" * eol * "y = 2  " * eol * "z = 3" * eol) == [(2, 6)]
            @test positions("a" * eol * "b" * eol * "c " * eol) == [(3, 2)]
            @test positions("a " * eol * "b" * eol * "c  " * eol) == [(1, 2), (3, 2)]
        end
    end

    @testset "the range is the spaces, without the line terminator" begin
        for eol in ("\n", "\r\n")
            @test covered("x = 1  " * eol) == ["  "]
            @test covered("x = 1" * eol * "y = 2 " * eol) == [" "]
            @test covered("a " * eol * "b    " * eol) == [" ", "    "]
        end
        @test [v.bufferrange for v in violations("x = 1  \ny = 2 \n")] == [6:7, 14:14]
        @test [v.bufferrange for v in violations("x = 1\r\ny = 2 \r\n")] == [13:13]
    end

    @testset "a line of spaces only" begin
        for eol in ("\n", "\r\n")
            @test positions("x = 1" * eol * "   " * eol * "y = 2" * eol) == [(2, 1)]
            @test covered("x = 1" * eol * "   " * eol * "y = 2" * eol) == ["   "]
        end
    end

    # The column counts characters, and so does the line of a position that comes after
    # characters that take more than one byte, on this line and on the lines before it.
    @testset "characters of two, three and four bytes" begin
        for char in ("é", "日", "🙂"), eol in ("\n", "\r\n")
            @test positions("# s$char  " * eol) == [(1, 5)]
            @test positions("# s$char$char $char " * eol) == [(1, 8)]
            @test positions("# $char$char$char" * eol * "y = 2 " * eol) == [(2, 6)]
            @test positions("# $char " * eol * "# $char$char  " * eol) == [(1, 4), (2, 5)]
            @test covered("# s$char  " * eol * "# s$char " * eol) == ["  ", " "]
        end
    end

    # Only spaces are reported, as the message says.
    @testset "other white space is not reported" begin
        @test isempty(violations("x = 1\t\n"))
        @test isempty(violations("x = 1 \t\n"))
        @test isempty(violations("x = 1\u00a0\n"))
        @test isempty(violations("x = 1\u3000\n"))
        # The spaces before a no-break space are not at the end of the line.
        @test isempty(violations("x = 1 \u00a0\n"))
    end
end
