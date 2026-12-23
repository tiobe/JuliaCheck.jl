#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files. That makes it easy to check exact positions and byte ranges, and to
insert non-standard line endings and files without a final newline, which Git or VSCode
would convert or complete.
=#
@testitem "AvoidNonAsciiCharacters.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.AvoidNonAsciiCharacters: Check

    # The source code is a `String`, or a view on a larger one, as can happen in practice.
    @testset "source code is $name" for (name, make) in (
        ("a String", identity),
        ("a view on a larger String", text -> SubString("XXXX" * text, 5)),
    )
        function violations(text)
            source = SourceFile(make(text); filename="test_file.jl")
            return Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])
        end
        positions(text) = [v.linepos for v in violations(text)]
        "The text each violation of `text` covers, sliced from the bytes of the source."
        function covered(text)
            return [String(codeunits(v.sourcefile.code)[v.bufferrange])
                    for v in violations(text)]
        end

        @testset "ASCII only" begin
            @test isempty(violations(""))
            @test isempty(violations("x = 1\n"))
            @test isempty(violations("my_variable_1 = f(x) + _hidden\n"))
        end

        @testset "operators and identifiers are reported" begin
            @test positions("e ∈ xs\n") == [(1, 3)]
            @test covered("e ∈ xs && e ≠ 1\n") == ["∈", "≠"]
            @test positions("x = 1\nω = 2\n") == [(2, 1)]
            @test covered("2π\n") == ["π"]
            @test covered("x₁ = 2\n") == ["₁"]
            @test covered("@∈ x\n") == ["∈"]
            @test covered("function ƒ(x) x end\n") == ["ƒ"]
        end

        # These depend on how JuliaSyntax parses them, so they are pinned down here.
        @testset "var\"...\" and the names of macros" begin
            # The name in `var"..."` is an identifier, although it is written in quotes.
            @test covered("x = var\"ω\"\n") == ["ω"]
            @test positions("var\"ω\" = 1\n") == [(1, 5)]
            # The name of a string or command macro is code, but its contents are not.
            @test covered("x = é\"abc\"\n") == ["é"]
            @test positions("x = é\"abc\"\n") == [(1, 5)]
            @test covered("x = é\"ω ∈ \$(ω)\"\n") == ["é"]
            @test covered("x = é`ω`\n") == ["é"]
            @test covered("@é \"ω\"\n") == ["é"]
            # Only the contents are exempt: with an ASCII name nothing is reported.
            @test isempty(violations("x = raw\"ω ∈\"\n"))
            @test isempty(violations("x = cmd`ω`\n"))
        end

        @testset "every character gets its own violation" begin
            @test positions("αβγ = 1\n") == [(1, 1), (1, 2), (1, 3)]
            @test covered("αβγ = 1\n") == ["α", "β", "γ"]
            @test length(violations("α = β\n")) == 2
        end

        @testset "columns are in characters, byte ranges in bytes" begin
            @test positions("ωω = 1\n") == [(1, 1), (1, 2)]
            # `ω` takes two bytes: the second one starts at byte 3.
            @test [v.bufferrange for v in violations("ωω = 1\n")] == [1:2, 3:4]
            # `😀` takes four bytes, and the ranges after it are shifted accordingly.
            @test covered("😀 = 1\n") == ["😀"]
            @test [v.bufferrange for v in violations("😀 = ω\n")] == [1:4, 8:9]
            @test positions("😀 = ω\n") == [(1, 1), (1, 5)]
        end

        @testset "line endings and the end of the file" begin
            for eol in ("\n", "\r\n")
                @test positions("a = 1" * eol * "b ≠ 2" * eol) == [(2, 3)]
            end
            # No line terminator at the end, and the last character is a multi-byte one.
            @test positions("a = 1\nb = ω") == [(2, 5)]
            @test covered("a = 1\nb = ω") == ["ω"]
            @test covered("ω") == ["ω"]
        end

        # JuliaSyntax sees a byte order mark as whitespace, so it is a token like any other.
        @testset "a byte order mark at the start of the file is exempt" begin
            bom = string(Char(0xFEFF))
            @test isempty(violations(bom))
            @test isempty(violations(bom * "x = 1\n"))
            @test isempty(violations(bom * "x = 1"))
            @test isempty(violations(bom * "x = 1\r\ny = 2\r\n"))
            @test isempty(violations(bom * "# café\n"))
            # The code after it is still checked, and the mark counts as a character.
            @test covered(bom * "ω = 1\n") == ["ω"]
            @test positions(bom * "ω = 1\n") == [(1, 2)]
            # Anywhere else it is a zero-width no-break space, and is reported.
            @test covered("x = 1\n" * bom * "y = 2\n") == [bom]
            @test positions("x = 1\n" * bom * "y = 2\n") == [(2, 1)]
            @test covered(" " * bom * "x = 1\n") == [bom]
            @test covered("x = 1\n" * bom) == [bom]
            # Only the first character of the file is the byte order mark.
            @test positions(bom * bom * "x = 1\n") == [(1, 2)]
        end

        @testset "comments are exempt" begin
            @test isempty(violations("# café ∈ ≠ °C 日本語\n"))
            @test isempty(violations("x = 1  # ≈ trailing comment\n"))
            @test isempty(violations("#= multiline ∈ ≠ =#\n"))
            @test isempty(violations("#= nested #= ∈ =# still ≠ =#\n"))
            # The code around a comment is still checked.
            @test covered("ω = 1  # ∈\n") == ["ω"]
            @test covered("#= ∈ =# ω = 1\n") == ["ω"]
        end

        @testset "the contents of strings and characters are exempt" begin
            @test isempty(violations("s = \"°C café 日本語\"\n"))
            @test isempty(violations("c = '°'\n"))
            @test isempty(violations("c = 'é'; d = '∈'\n"))
            @test isempty(violations("cmd = `echo café`\n"))
            @test isempty(violations("r = r\"é+\"\n"))
            @test isempty(violations("r = raw\"∈ ≠\"\n"))
            @test isempty(violations("s = \"\"\"\nmany ∈ lines\n é\n\"\"\"\n"))
            @test isempty(violations("\"\"\"\nA docstring: ∈ and °C.\n\"\"\"\nf() = 1\n"))
        end

        @testset "code interpolated in a string is checked" begin
            @test covered("s = \"é \$(ω ≥ 1) é\"\n") == ["ω", "≥"]
            @test covered("s = \"\$ω is é\"\n") == ["ω"]
            @test positions("s = \"é \$(ω)\"\n") == [(1, 10)]
        end

        # JuliaSyntax makes the whole body of a command one `CmdString` token, interpolation
        # included, so unlike in a string the interpolated code is not seen. This pins that
        # behaviour, so a change in JuliaSyntax does not alter the rule unnoticed.
        @testset "interpolation in a command string is exempt" begin
            @test isempty(violations("cmd = `echo é \$(ω)`\n"))
            @test isempty(violations("cmd = `echo \$ω`\n"))
            @test isempty(violations("cmd = ```echo é \$(ω ≥ 1)```\n"))
            # The same text in an ordinary string is checked, as above.
            @test covered("s = \"echo é \$(ω)\"\n") == ["ω"]
            # The code around the command is still checked.
            @test covered("ω = `echo é \$(ω)`\n") == ["ω"]
        end

        @testset "code in quote blocks and @eval is checked" begin
            @test covered("q = quote\n    Δ = 1\nend\n") == ["Δ"]
            @test covered("@eval Δ = 1\n") == ["Δ"]
            @test covered("q = :(ω + 1)\n") == ["ω"]
        end

        @testset "the violation message names the character" begin
            violation = only(violations("e ∈ xs\n"))
            @test violation.msg == "Non-ASCII character '∈' (U+2208)"
            @test only(violations("π = 3\n")).msg == "Non-ASCII character 'π' (U+03C0)"
            @test only(violations("😀 = 3\n")).msg == "Non-ASCII character '😀' (U+1F600)"
        end

        # The characters are made from their code points: invisible ones in the source of
        # this test would be unreadable.
        @testset "invisible characters are never printed" begin
            invisible = [
                0xFEFF,  # Byte order mark, in the middle of the file.
                0x00A0, 0x2003, 0x3000,  # No-break space, em space, ideographic space.
                0x0085,  # Next line, a control character that counts as whitespace.
                0x0301, 0xFE0F,  # Combining acute accent, variation selector 16.
                0x115F, 0x1160, 0x3164, 0xFFA0,  # The Hangul fillers.
            ]
            for codepoint in invisible
                hex = uppercase(string(codepoint, base=16, pad=4))
                # Between an identifier and a space, so that it is part of valid code.
                messages = [v.msg for v in violations("x" * Char(codepoint) * " = 1\n")]
                @test messages == ["Non-ASCII invisible character (U+$hex)"]
                @test all(isascii, only(messages))
            end
            # Visible characters are still shown.
            for char in ('ω', '°', '😀')
                messages = [v.msg for v in violations("x" * char * " = 1\n")]
                @test only(messages) == "Non-ASCII character '$char' " *
                    "(U+$(uppercase(string(UInt32(char), base=16, pad=4))))"
            end
        end
    end
end
