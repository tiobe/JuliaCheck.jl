#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files: the indentations are built from spaces, tabs and other white space, which
a test file with indented lines could not show clearly.
=#
@testitem "IndentationLevelsAreFourSpaces.jl" begin
    using JuliaCheck: Analysis, CharacterHelpers, IndentationHelpers
    using JuliaSyntax: SourceFile
    using .Analysis.IndentationLevelsAreFourSpaces: Check
    using .CharacterHelpers: BYTE_ORDER_MARK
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

    @testset "only spaces and tabs are indentation" begin
        for eol in eols
            # White space that is not a space or a tab (a no-break space of 2 bytes, an
            # ideographic space of 3 bytes, a form feed) does not count, and it ends the
            # indentation. The first of them is reported by `avoid-non-ascii-characters`.
            others = ["\u00a0", "\u3000", "\f", "\u00a0\u00a0\u00a0", "\u00a0  "]
            @test reported(others; eol) == []
            wrong = ["  \u00a0", "  \f", " \u3000   ", "\t \u00a0"]
            @test reported(wrong; eol) == sort(wrong)
            right = ["    \u00a0", "\t\u00a0", "        \u3000  ", "    \f  "]
            @test reported(right; eol) == []
        end
    end

    @testset "like indentation_width, whatever the characters" begin
        characters = [" ", "\t", "\u00a0", "\u3000", "\f"]
        indentations = unique([
            join(chars) for n in 0:4 for chars in Iterators.product(fill(characters, n)...)
        ])
        expected = [i for i in indentations if rem(indentation_width(i), 4) != 0]
        @test !isempty(expected)
        for eol in eols
            @test reported(indentations; eol) == sort(expected)
        end
    end

    @testset "the range is the spaces and tabs, in bytes" begin
        for eol in eols
            # Characters of 2, 3 and 4 bytes before the line, and after the indentation.
            before = "s = \"é∈😀\"$eol"
            for indentation in [" ", "  ", "   ", "\t ", "     "]
                for after in ["", "\u00a0", "\u3000", "\u00a0  "]
                    code = "begin$eol$(before)$(indentation)$(after)x = 1$(eol)end$eol"
                    violation = only(violations_of(code))
                    @test violation.linepos == (3, 1)
                    @test code[violation.bufferrange] == indentation
                end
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

    @testset "the first line of the file" begin
        for eol in eols
            for indentation in ["", "    ", "\t", "        ", "\t    "]
                @test lines_of("$(indentation)x = 1$(eol)begin$(eol)end$eol") == []
            end
            for indentation in [" ", "  ", "   ", "     ", " \t", "\t "]
                @test lines_of("$(indentation)x = 1$(eol)begin$(eol)end$eol") == [1]
            end
            # The line of a comment is indented as well, and the range is its indentation.
            code = "  # comment$(eol)x = 1$eol"
            @test lines_of(code) == [1]
            @test code[only(violations_of(code)).bufferrange] == "  "
            # The other lines are still checked, and a line without code has no indentation.
            @test lines_of("  x = 1$(eol)begin$(eol)  y = 2$(eol)end$eol") == [1, 3]
            @test lines_of("  ") == []
            @test lines_of("   $eol    x = 1$eol") == []
            @test lines_of("   $eol  x = 1$eol") == [2]
        end
    end

    @testset "a byte order mark at the start of the file is not indentation" begin
        mark = string(BYTE_ORDER_MARK)
        for eol in eols
            @test lines_of(mark * "x = 1$(eol)begin$(eol)end$eol") == []
            @test lines_of(mark * "    x = 1$eol") == []
            @test lines_of(mark * "\tx = 1$eol") == []
            @test lines_of(mark) == []
            @test lines_of(mark * "  ") == []
            # The indentation after it is checked, and the range does not include the mark.
            for indentation in [" ", "  ", "   ", "\t ", "     "]
                code = mark * indentation * "x = 1$eol"
                violation = only(violations_of(code))
                @test violation.linepos[1] == 1
                @test code[violation.bufferrange] == indentation
            end
            # The other lines are checked as before.
            @test lines_of(mark * "x = 1$(eol)begin$(eol)  y = 2$(eol)end$eol") == [3]
        end
    end
end

@testitem "Indentation is only checked at the start of a statement" begin
    using JuliaCheck: Analysis
    using JuliaSyntax: SourceFile
    using .Analysis.IndentationLevelsAreFourSpaces: Check

    "The numbers of the lines of `code` that the rule reports."
    function lines_of(code)
        source = SourceFile(code; filename="test_file.jl")
        violations = Analysis.run_analysis(source, Analysis.Check[Check()])
        return sort([v.linepos[1] for v in violations])
    end

    # Lines that continue a statement.
    for code in (
        "function f(a,\n  b)\nend", "x = g(a,\n  b\n  )", "x = [1,\n  2]",
        "x = a &&\n  b", "x =\n  1", "f = x ->\n  x", "f(x) =\n  x",
        "if a &&\n  b\nend", "x = (a;\n  b)", "let a = 1,\n  b = 2\nend",
        "x = f(a, # why\n  # more\n  b)", "using A: b,\n  c", "x = a ? b :\n  c",
    )
        @test lines_of(code) == []
    end

    # Lines that start a statement, or with the keyword of one.
    for code in (
        "function f()\n  x\nend", "struct S\n  a\nend", "module M\n  x\nend",
        "if a\n  b\nend", "while a\n  b\nend", "for i in v\n  b\nend",
        "let a = 1\n  b\nend", "begin\n  b\nend", "quote\n  b\nend",
        "f() do x\n  x\nend", "g(function ()\n  x\nend)", "x = [begin\n  1\nend]",
        "function f()\n  # comment\n    x\nend",
        "function f()\n  \"text\"\nend", "\"doc\"\n  function f end", "x = 1\n  y = 2",
    )
        @test lines_of(code) == [2]
    end

    @test lines_of("function f()\n    x\n  # comment\nend") == [3]
    for keyword in ("else", "elseif b")
        @test lines_of("if a\n    x\n  $keyword\n    y\nend") == [3]
    end
    for keyword in ("catch", "finally")
        @test lines_of("try\n    x\n  $keyword\n    y\nend") == [3]
    end
    @test lines_of("begin\n    x = f(a,\n  b)\n  end") == [4]
end
