using TestItems: @testitem

@testitem "The JSON printer and a range that ends in a multi-byte character" begin
    using JuliaCheck: Analysis, Output
    using JuliaSyntax: SourceFile
    using JSON3
    using .Analysis.IndentationLevelOfComments
    using .Analysis.LineLengthLimit
    using .Analysis.FunctionIdentifiersInLowerSnakeCase

    """
    The line and column where each violation of the check starts and ends, as the JSON
    printer gives them. The end column is the one after the last character of the range.
    """
    function positions(text, check)
        source = SourceFile(text; filename="test_file.jl")
        violations = Analysis.run_analysis(source, Analysis.Check[check])
        printer = Output.select_violation_printer("json")
        return mktempdir() do dir
            file = joinpath(dir, "violations.json")
            Output.print_violations(printer, file, violations)
            return [(v.line_start, v.column_start, v.line_end, v.column_end)
                    for v in JSON3.read(read(file, String))]
        end
    end

    # A range that is the text of a line, and one that is the name of a function, the range
    # of a syntax node. They end on the same column when the last character takes one byte
    # or two, three or four.
    comment = IndentationLevelOfComments.Check()
    naming = FunctionIdentifiersInLowerSnakeCase.Check()
    for last_character in ("e", "é", "日", "🙂")
        @test positions("x = 1\n  # caf$last_character\ny = 2\n", comment) == [(2, 3, 2, 9)]
        text = "function Caf$last_character()\nend\n"
        @test positions(text, naming) == [(1, 10, 1, 14)]
    end

    # The part of a long line that exceeds the limit, up to the end of the line.
    long = "# " * "a"^90 * "ééé" * "\n"
    @test positions(long, LineLengthLimit.Check()) == [(1, 93, 1, 96)]
    long = "# " * "a"^90 * "e" * "\n"
    @test positions(long, LineLengthLimit.Check()) == [(1, 93, 1, 94)]
    long = "# " * "a"^91 * "🙂" * "\n"
    @test positions(long, LineLengthLimit.Check()) == [(1, 93, 1, 95)]

    # A range that ends on the last line, without line terminator.
    @test positions("x = 1\n  # café", comment) == [(2, 3, 2, 9)]
end
