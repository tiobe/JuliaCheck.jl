using TestItems: @testitem

@testitem "The JSON printer and a range that ends in a multi-byte character" begin
    using JuliaCheck: Analysis, Output
    using JuliaSyntax: SourceFile
    using JSON3
    using .Analysis.IndentationLevelOfComments
    using .Analysis.LineLengthLimit
    using .Analysis.FunctionIdentifiersInLowerSnakeCase
    using .Analysis.AvoidNonAsciiCharacters

    """
    The line and column where each violation of the check starts and ends, as the JSON
    printer gives them. The end column is the one after the last character of the range.
    """
    function positions(text, check)
        source = SourceFile(text; filename="test_file.jl")
        violations = Analysis.run_analysis(source, Analysis.AbstractCheck[check])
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

    # The range of a character that takes one byte or two, three or four, which ends on its
    # last byte. It is the rule with most of the reports that end in a multi-byte character.
    ascii = AvoidNonAsciiCharacters.Check()
    for char in ("é", "日", "🙂")
        @test positions("$char = 1\n", ascii) == [(1, 1, 1, 2)]
        @test positions("x = 1\n$char$char = 1\n", ascii) == [(2, 1, 2, 2), (2, 2, 2, 3)]
        @test positions("x = 1\ny = $char", ascii) == [(2, 5, 2, 6)]
    end
end

@testitem "The JSON printer and a source file that does not start at byte 1" begin
    using JuliaCheck: Analysis, Output
    using JuliaSyntax: SourceFile
    using JSON3
    using .Analysis.AvoidNonAsciiCharacters

    # The bytes of the file are numbered from `first_index`. In "aéb" with `first_index=2`,
    # `a` is byte 2, `é` is bytes 3 and 4, and `b` is byte 5.
    source = SourceFile("aéb\n"; filename="test_file.jl", first_index=2)
    check = AvoidNonAsciiCharacters.Check()
    printer = Output.select_violation_printer("json")
    mktempdir() do dir
        file = joinpath(dir, "violations.json")
        for (range, end_column) in ((3:4, 3), (3:3, 3), (2:2, 2), (5:5, 4))
            violation = Analysis.Violation(check, source, (1, 2), range, "message")
            Output.print_violations(printer, file, [violation])
            reported = only(JSON3.read(read(file, String)))
            @test (reported.line_end, reported.column_end) == (1, end_column)
        end
    end
end

@testitem "The highlighting printer and a range that ends in a multi-byte character" begin
    using JuliaCheck: Analysis, Output
    using JuliaSyntax: SourceFile
    using .Analysis.LineLengthLimit
    using .Analysis.AvoidNonAsciiCharacters

    # What the printer writes to the standard output for the violations of the check.
    function printed(text, check)
        source = SourceFile(text; filename="test_file.jl")
        violations = Analysis.run_analysis(source, Analysis.AbstractCheck[check])
        printer = Output.select_violation_printer("highlighting")
        return mktempdir() do dir
            file = joinpath(dir, "output.txt")
            open(file, "w") do io
                redirect_stdout(() -> Output.print_violations(printer, "", violations), io)
            end
            return read(file, String)
        end
    end

    # The range of a line helper ends on the first byte of the last character...
    line = "# " * "a"^91 * "🙂"
    output = printed(line * "\n", LineLengthLimit.Check())
    @test occursin(line, output)
    @test occursin("Line is 94 characters long", output)

    # ...and the range of a character ends on its last byte.
    for char in ("é", "日", "🙂")
        shown = printed("x = 1\n$char = 1\n", AvoidNonAsciiCharacters.Check())
        @test occursin("$char = 1", shown)
        @test occursin("test_file.jl(2, 1)", shown)
    end
end
