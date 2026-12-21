#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files. The reason for this is to more easily insert non-standard line endings and
prevent these from being auto-converted out by e.g. Git or VSCode.
=#
@testitem "LineLengthLimit.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.LineLengthLimit: Check
    using .JuliaCheck.LineHelpers: source_lines, byte_range_from_char

    "A comment of `n` characters."
    comment(n) = "#" * "-"^(n - 1)

    function violations(text; options...)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.Check[Check(; options...)])
    end
    positions(text; options...) = [v.linepos for v in violations(text; options...)]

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

    @testset "the last line may end in a multi-byte character" begin
        @test positions("# " * "é"^91) == [(1, 93)]
        @test isempty(violations("# " * "é"^90))
        @test positions(comment(10) * "\n" * "# " * "🙂"^91) == [(2, 93)]
    end

    @testset "the violation covers exactly the part that exceeds the limit" begin
        text = comment(10) * "\n" * "# " * "é"^95 * "\r\n" * comment(5) * "\n"
        violation = only(violations(text))
        @test violation.linepos == (2, 93)
        # The range ends on the first byte of the last character, like the range of a green
        # leaf, so it is an index range of the text.
        excess = text[violation.bufferrange]
        @test excess == "é"^5  # Without the line terminator.
        @test violation.msg == "Line is 97 characters long, the limit is 92."
    end

    @testset "the option max_line_length" begin
        @test Check().max_line_length == 92
        @test Analysis.options(Check) == (max_line_length=Int,)
        # The synopsis is a constant: the option changes the message of a violation only.
        @test Analysis.synopsis(Check()) ==
            "A line of Julia code is limited to 92 characters by default"

        check = Check(max_line_length=20)
        @test Analysis.synopsis(check) == Analysis.synopsis(Check())
        @test isempty(violations(comment(20) * "\n"; max_line_length=20))
        @test positions(comment(21) * "\n"; max_line_length=20) == [(1, 21)]
        # The default limit is not the limit any more, in either direction.
        @test isempty(violations(comment(93) * "\n"; max_line_length=100))
        @test positions(comment(25) * "\n"; max_line_length=20) == [(1, 21)]
        violation = only(violations(comment(25) * "\n"; max_line_length=20))
        @test violation.msg == "Line is 25 characters long, the limit is 20."
        # Characters, not bytes, with another limit too.
        @test isempty(violations("# " * "é"^8 * "\n"; max_line_length=10))
        @test positions("# " * "é"^9 * "\n"; max_line_length=10) == [(1, 11)]
        @test_throws ArgumentError Check(max_line_length=0)
        @test_throws ArgumentError Check(max_line_length=-1)
    end

    @testset "source_lines" begin
        function lines(text)
            return [(nr, String(line)) for (nr, line) in source_lines(SourceFile(text))]
        end
        @test lines("a\nbb\r\nccc") == [(1, "a"), (2, "bb"), (3, "ccc")]
        @test lines("a\n") == [(1, "a")]
        @test lines("a\n\n") == [(1, "a"), (2, "")]
        @test lines("") == [(1, "")]
        # A last line without terminator may end in a multi-byte character.
        @test lines("a\nbb\r\ncccé") == [(1, "a"), (2, "bb"), (3, "cccé")]
        @test lines("éé") == [(1, "éé")]
        @test lines("é\né\n") == [(1, "é"), (2, "é")]
        # Exactly one terminator is removed, and only `\n` or `\r\n`: a lone `\r` is not a
        # line ending, so it stays part of the line.
        @test lines("ab\r\r\n") == [(1, "ab\r")]
        @test lines("ab\r") == [(1, "ab\r")]
        @test lines("a\rb\rc\r") == [(1, "a\rb\rc\r")]
    end

    # `byte_range_from_char` relies on `line.offset` locating the line in `source.code`. That
    # holds for a plain `String`, but a source whose code is a view on a larger string is
    # the case that can go wrong, so both are tested.
    @testset "source code is $name" for (name, make) in (
        ("a String", identity),
        ("a view on a larger String", text -> SubString("XXXX" * text, 5)),
    )
        @testset "source_lines offsets" begin
            source = SourceFile(make("a\nbé\r\nccc"))
            lines = [line for (_, line) in source_lines(source)]
            # Counted in bytes, also after the line terminator has been removed.
            @test [line.offset for line in lines] == [0, 2, 7]
            for line in lines
                @test codeunits(source.code)[line.offset .+ (1:ncodeunits(line))] ==
                    codeunits(line)
            end
        end

        @testset "byte_range_from_char" begin
            "The text `byte_range_from_char` selects on line `line_nr`, from `char_nr` on."
            function selected(text, line_nr, char_nr)
                source = SourceFile(make(text))
                _, line = collect(source_lines(source))[line_nr]
                return source.code[byte_range_from_char(line, char_nr)]
            end
            @test selected("abc\ndef\n", 1, 1) == "abc"
            @test selected("abc\ndef\n", 1, 3) == "c"
            # Not the first line, so the range has to be shifted by the line's offset.
            @test selected("abc\ndef\n", 2, 2) == "ef"
            # The range never includes the line terminator.
            @test selected("abc\r\ndef\r\n", 2, 3) == "f"
            @test selected("abc\r\ndef\r\n", 1, 3) == "c"
            # Characters, not bytes: `é` takes two bytes and `🙂` four.
            @test selected("aéb\ncéd\n", 1, 2) == "éb"
            @test selected("aéb\ncéd\n", 2, 3) == "d"
            @test selected("a🙂b\n", 1, 3) == "b"
            # The last line, without terminator, ending in a multi-byte character.
            @test selected("ab\ncé", 2, 2) == "é"
            @test selected("abc", 1, 3) == "c"
        end
    end
end
