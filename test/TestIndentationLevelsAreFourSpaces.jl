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
        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])
    end

    "The numbers of the lines of `code` that the rule reports, in order."
    lines_of(code) = sort([v.linepos[1] for v in violations_of(code)])

    """
    The indentations of `indentations` that are reported when each of them indents a line
    of code, in one source whose lines end with `eol`.
    """
    function reported(indentations; eol="\n")
        # A line that is right ends the block of lines with the same indentation.
        lines = ["$(indentation)x = 1$(eol)    y = 2$eol" for indentation in indentations]
        violations = violations_of("begin$eol" * join(lines) * "end$eol")
        # Line 1 is `begin`, and each indentation is followed by a line: line n has number n/2.
        return sort([indentations[v.linepos[1] ÷ 2] for v in violations])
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

@testitem "Continuation lines can be lined up with what they continue" begin
    using JuliaCheck: Analysis
    using JuliaSyntax: SourceFile
    using .Analysis.IndentationLevelsAreFourSpaces: Check

    "The numbers of the lines of `code` that the rule reports."
    function lines_of(code)
        source = SourceFile(code; filename="test_file.jl")
        violations = Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])
        return sort([v.linepos[1] for v in violations])
    end

    for code in (
        "f(a,\n  b)", "x = g(a,\n      b\n     )", "x = [1,\n     2]",
        "x = [1 2\n     3 4]", "T{A,\n  B}", "f(;  a,\n     b)", "f(x; a,\n     b)",
        "g(f(a,\n    b),\n  c)", "f(α, g(a,\n       b))",
        "f(a,\n  # why\n  b)", "function f()\n    return a ||\n           b\nend",
        "x = a &&\n    b &&\n    c", "if a ||\n   b\nend", "f(x, a ||\n     b)",
        "x = a ||\n    b ||\n    c", "@test a ==\n      b", "xs = v |>\n     f",
        "let a = 1,\n    b = 2\nend",
    )
        @test lines_of(code) == []
    end

    for code in (
        "f(a,\n b)", "f(\n  a)", "f(a, g(b,\n  c))",
        "x = a &&\n  b", "x =\n  1", "return a ||\n  b", "f(x) =\n  x",
        "x = foo(a) do y\n  y\nend",
    )
        @test lines_of(code) == [2]
    end

    @test lines_of("x = g(a,\n      b\n   )") == [3]

    # A line that starts a statement is not lined up with anything.
    for code in (
        "function f()\n  x\nend", "g(function ()\n  x\nend)", "x = 1\n  y = 2",
        "if a\n    b\n  else\nend",
    )
        @test !isempty(lines_of(code))
    end
end

@testitem "Wrong indentation is reported once for a block, and options of alignment" begin
    using JuliaCheck: Analysis
    using JuliaSyntax: SourceFile
    using .Analysis.IndentationLevelsAreFourSpaces: Check

    function lines_of(code; options...)
        source = SourceFile(code; filename="test_file.jl")
        violations = Analysis.run_analysis(source, Analysis.AbstractCheck[Check(; options...)])
        return sort([v.linepos[1] for v in violations])
    end

    @test lines_of("x = f(a,\n  b,\n  c,\n\n  d)") == [2]
    @test lines_of("begin\n  a\n  b\nend") == [2]
    @test lines_of("begin\n  a\n   b\n  c\nend") == [2, 3, 4]
    @test lines_of("begin\n  a\n    b\n  c\nend") == [2, 4]

    for code in ("export aa,\n       bb", "using A: bb,\n         cc",
            "using Abc,\n      Def", "import A.B: c,\n            d",
            "public aa,\n       bb", "module M\n    export aa,\n           bb\nend")
        @test lines_of(code) == []
    end
    @test lines_of("export aa,\n     bb") == [2]

    for code in ("f(aa, bb,\n      cc)", "@enum(T, AA,\n         BB)",
            "f(a; bbb, cc=1,\n          d)")
        @test lines_of(code) == []
        @test lines_of(code; align_with_any_item=false) == [2]
    end
    # Only the items on the line of the bracket count.
    @test lines_of("f(a,\n    b, cc,\n       d)") == [3]
    @test lines_of("f(aaa,\n  bb)"; align_with_any_item=false) == []
    @test lines_of("f(aaa,\n   bb)"; align_with_any_item=false) == [2]
end
