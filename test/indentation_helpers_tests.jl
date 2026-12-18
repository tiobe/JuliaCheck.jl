using TestItems: @testitem

@testitem "Width of indentation" begin
    using JuliaCheck: IndentationHelpers
    using .IndentationHelpers: indentation_width

    @test indentation_width("") == 0
    @test indentation_width("code") == 0
    @test indentation_width("    code") == 4
    @test indentation_width("  code") == 2

    # A tab counts for four columns, as in indentation-levels-are-four-spaces.
    @test indentation_width("\tcode") == 4
    @test indentation_width("\t\tcode") == 8
    @test indentation_width("  \t code") == 7

    # Only spaces and tabs are indentation: a line break or any other character ends it.
    @test indentation_width("  \n  code") == 2
    @test indentation_width("   \r\n") == 3
    @test indentation_width("  # comment") == 2
    @test indentation_width("   é") == 3
    @test indentation_width("    ") == 4
end

@testitem "The width rule counts a tab like the helpers" begin
    using JuliaCheck: Analysis, IndentationHelpers
    using JuliaSyntax: SourceFile
    using .Analysis.IndentationLevelsAreFourSpaces: Check
    using .IndentationHelpers: indentation_width

    "Whether `indentation-levels-are-four-spaces` reports the line `<indentation>x = 1`."
    function reported(indentation)
        source = SourceFile("begin\n$(indentation)x = 1\nend\n"; filename="test_file.jl")
        return !isempty(Analysis.run_analysis(source, Analysis.Check[Check()]))
    end

    # The rule reports an indentation that is not a multiple of four columns, with a tab
    # counting for the columns that `indentation_width` gives it, in any mix with spaces.
    for before in 0:5, tabs in 0:2, after in 0:5
        indentation = " "^before * "\t"^tabs * " "^after
        @test reported(indentation) == (rem(indentation_width(indentation), 4) != 0)
    end
end

@testitem "Indentation of a line" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: IndentationHelpers
    using .IndentationHelpers: line_indentation

    source = SourceFile("a\n  b\r\n\tc\n\n   \n    é\n      last")
    @test line_indentation(source, 1) == 0
    @test line_indentation(source, 2) == 2
    @test line_indentation(source, 3) == 4
    # A line that is empty, or that holds whitespace only.
    @test line_indentation(source, 4) == 0
    @test line_indentation(source, 5) == 3
    @test line_indentation(source, 6) == 4
    # The last line has no line terminator.
    @test line_indentation(source, 7) == 6
end

@testitem "A byte that starts or ends a line" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: IndentationHelpers
    using .IndentationHelpers: starts_line, ends_line

    text = "# one\n  # two  \r\nx = 1 # three\n\t#= four =# y\né # five"
    source = SourceFile(text)
    "The byte range of the first occurrence of `needle` in the text."
    function range_of(needle)
        found = findfirst(needle, text)
        return first(found):last(found)
    end

    # A comment at the start of the line, with or without indentation.
    @test starts_line(source, first(range_of("# one")))
    @test starts_line(source, first(range_of("# two")))
    @test starts_line(source, first(range_of("#= four")))
    # After code, even if it is a single character, it does not start the line.
    @test !starts_line(source, first(range_of("# three")))
    @test !starts_line(source, first(range_of("# five")))

    # Nothing, or whitespace, follows the end of a comment before the line break.
    @test ends_line(source, last(range_of("# one")))
    @test ends_line(source, last(range_of("# two")))
    @test ends_line(source, last(range_of("# three")))
    @test ends_line(source, last(range_of("# five")))
    # Code follows `=#`.
    @test !ends_line(source, last(range_of("=#")))
    @test ends_line(source, ncodeunits(text))
    # The end of a comment may be the last byte of a character that has several.
    @test ends_line(SourceFile("# é\nx"), 4)
    @test ends_line(SourceFile("#= é =#  \n"), 8)
    @test !ends_line(SourceFile("#= é =# x"), 8)
end

@testitem "Lines of a comment" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: IndentationHelpers
    using .IndentationHelpers: comment_line_numbers

    text = "x = 1\n# one\n    #= two\n\n  inner\n   \n=#\ny = 2 #= three =#\n"
    source = SourceFile(text)
    "The numbers of the lines from the first `from` in the text to the first `to` after it."
    function lines(from, to)
        start = first(findfirst(from, text))
        stop = last(findnext(to, text, start))
        return comment_line_numbers(source, start:stop)
    end

    @test lines("# one", "# one") == [2]
    # The empty lines and the lines of whitespace in a comment are not part of the result,
    # the first line and the last line are.
    @test lines("#= two", "=#") == [3, 5, 7]
    @test lines("#= three", "=#") == [8]
    # A comment with a character of several bytes at its end.
    unicode = SourceFile("#= é\né =#")
    @test comment_line_numbers(unicode, 1:ncodeunits("#= é\né =#")) == [1, 2]
end
