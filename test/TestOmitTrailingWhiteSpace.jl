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
        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])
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

    @testset "tabs and the other white space that does not end a line" begin
        for eol in ("\n", "\r\n")
            @test positions("x = 1\t" * eol) == [(1, 6)]
            @test covered("x = 1\t\t" * eol) == ["\t\t"]
            @test covered("x = 1\u00a0" * eol) == ["\u00a0"]     # No-break space.
            @test covered("x = 1\u3000" * eol) == ["\u3000"]     # Ideographic space.
            @test covered("x = 1\u2003" * eol) == ["\u2003"]     # Em space.
            # A run of them, with spaces, is one report.
            @test covered("x = 1 \t\u00a0 " * eol) == [" \t\u00a0 "]
            @test positions("a" * eol * "b \t\u00a0" * eol) == [(2, 2)]
        end
        # In the middle of a line they are not at the end of it.
        @test isempty(violations("x\t=\t1\n"))
        @test isempty(violations("x\u00a0=\u00a01\n"))
        @test isempty(violations("x = 1 \u00a0; y = 2\n"))
        # A character that ends a line is not white space at the end of it.
        @test isempty(violations("# a line\u2028separator\n"))
        @test isempty(violations("# a line\u2029\n"))
    end

    # The column counts characters: a no-break space takes two bytes, an ideographic space three.
    @testset "white space of two and three bytes" begin
        for eol in ("\n", "\r\n")
            @test positions("# é\u00a0" * eol) == [(1, 4)]
            @test positions("# 日\u3000 " * eol * "x = 1\u00a0\u00a0" * eol) == [(1, 4), (2, 6)]
            @test positions("# 🙂\u00a0\u3000" * eol * "y\u00a0" * eol) == [(1, 4), (2, 2)]
        end
        # The range ends on the first byte of its last character, like the range of a leaf,
        # so the text can be indexed with it: no-break space is the bytes 6 and 7.
        text = "x = 1\u00a0\ny = 2 \u3000\n"
        @test [v.bufferrange for v in violations(text)] == [6:6, 14:15]
        @test covered(text) == ["\u00a0", " \u3000"]
    end

    @testset "the last line has no line terminator" begin
        @test positions("x = 1  ") == [(1, 6)]
        @test covered("x = 1  ") == ["  "]
        @test positions("x = 1\ny = 2  ") == [(2, 6)]
        @test covered("x = 1\ny = 2 ") == [" "]
        @test positions("x = 1\r\ny = 2  ") == [(2, 6)]
        @test positions("x = 1\t") == [(1, 6)]
        @test covered("x = 1\u00a0") == ["\u00a0"]
        @test covered("x = 1 \u3000") == [" \u3000"]
        @test positions("# é\u00a0") == [(1, 4)]
        # Nothing but white space, in the file or on the last line.
        @test positions("  ") == [(1, 1)]
        @test positions("x = 1\n  ") == [(2, 1)]
        @test positions("x = 1\r\n\t") == [(2, 1)]
        # With and without a terminator at the end, and with a trailing space before it.
        @test positions("x = 1  \n") == [(1, 6)]
        @test positions("x = 1  \ny = 2  ") == [(1, 6), (2, 6)]
        @test isempty(violations("x = 1\n"))
        @test isempty(violations("x = 1\n\n"))
        @test isempty(violations("x = 1"))
    end

    # The text of comments and strings is checked as well: it is not code, but the white
    # space at the end of its lines is as invisible and as noisy in a diff.
    @testset "comments and strings" begin
        @test positions("# a comment  \nx = 1\n") == [(1, 12)]
        @test positions("x = 1  # a comment \n") == [(1, 19)]
        @test positions("#= a block\n comment =#  \n") == [(2, 12)]
        @test positions("s = \"\"\"\nsome text \nmore\n\"\"\"\n") == [(2, 10)]
        @test positions("\"\"\"\nA docstring\t\n\"\"\"\nf() = 1\n") == [(2, 12)]
    end
end
