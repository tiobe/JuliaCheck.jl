@testitem "Character helpers" begin
    using .JuliaCheck.CharacterHelpers: BYTE_ORDER_MARK, codepoint_label, is_visible
    using .JuliaCheck.CharacterHelpers: non_ascii_chars, without_byte_order_mark

    # Characters are made from their code points: invisible ones in the source of this test
    # would be unreadable.
    chars(codepoints...) = [Char(codepoint) for codepoint in codepoints]

    @testset "without_byte_order_mark" begin
        mark = string(BYTE_ORDER_MARK)
        @test BYTE_ORDER_MARK == Char(0xFEFF)
        @test without_byte_order_mark(mark * "x = 1") == "x = 1"
        @test without_byte_order_mark(mark * "é∈😀") == "é∈😀"
        @test without_byte_order_mark(mark) == ""
        # Nothing to remove.
        @test without_byte_order_mark("x = 1") == "x = 1"
        @test without_byte_order_mark("") == ""
        # Only one mark, and only at the start.
        @test without_byte_order_mark(mark * mark * "x") == mark * "x"
        @test without_byte_order_mark("x" * mark) == "x" * mark
        @test without_byte_order_mark(" " * mark) == " " * mark
        # The result is a view, also of a view that starts at the mark.
        @test without_byte_order_mark(mark * "x") isa SubString
        @test without_byte_order_mark(SubString("a" * mark * "b", 2)) == "b"
    end

    @testset "non_ascii_chars" begin
        @testset "nothing for ASCII" begin
            @test isempty(non_ascii_chars(""))
            @test isempty(non_ascii_chars("x = 1\n"))
            @test isempty(non_ascii_chars("tab\tand\r\nline endings\0"))
        end

        @testset "the byte range and the character of each" begin
            @test non_ascii_chars("∈") == [(1:3, '∈')]
            @test non_ascii_chars("e ∈ xs") == [(3:5, '∈')]
            @test non_ascii_chars("x₁") == [(2:4, '₁')]
        end

        @testset "ranges are in bytes: 1, 2, 3 and 4 bytes per character" begin
            @test non_ascii_chars("ωω") == [(1:2, 'ω'), (3:4, 'ω')]
            @test non_ascii_chars("aéb∈c😀d") ==
                [(2:3, 'é'), (5:7, '∈'), (9:12, '😀')]
            # Each range holds exactly the bytes of its character.
            text = "aé∈😀z"
            for (range, char) in non_ascii_chars(text)
                @test String(codeunits(text)[range]) == string(char)
            end
        end

        @testset "every non-ASCII character is given, repeated ones too" begin
            @test [char for (_, char) in non_ascii_chars("αβγ")] == ['α', 'β', 'γ']
            @test length(non_ascii_chars("α = α + α")) == 3
        end

        @testset "invisible characters are given too" begin
            for char in chars(0xFEFF, 0x00A0, 0x0301, 0xFE0F, 0x3164)
                @test non_ascii_chars("x" * char * "y") == [(2:1 + ncodeunits(char), char)]
            end
        end

        @testset "the ranges of a view on a larger string start from the view" begin
            view = SubString("XXXXωx∈", 5)
            @test non_ascii_chars(view) == [(1:2, 'ω'), (4:6, '∈')]
            # A view that ends before the end of the string. Its last index is the first
            # byte of its last character, which here is the multi-byte `∈`.
            @test non_ascii_chars(SubString("a∈b∈c", 1, 2)) == [(2:4, '∈')]
            @test isempty(non_ascii_chars(SubString("ωωxyz", 5)))
        end
    end

    @testset "is_visible" begin
        @testset "characters that draw a glyph" begin
            for char in ('a', 'Z', '1', '+', '-', '~', 'ω', 'é', '∈', '≠', '°', '日', '😀')
                @test is_visible(char)
            end
        end

        @testset "spaces are not visible" begin
            @test !is_visible(' ')
            @test !is_visible('\t')
            @test !is_visible('\n')
            # No-break space, en space, em space, ideographic space, next line.
            for char in chars(0x00A0, 0x2002, 0x2003, 0x3000, 0x0085)
                @test !is_visible(char)
            end
        end

        @testset "control and format characters are not visible" begin
            # NUL, escape, delete, zero-width space and joiners, byte order mark.
            for char in chars(0x0000, 0x001B, 0x007F, 0x200B, 0x200C, 0x200D, 0xFEFF)
                @test !is_visible(char)
            end
        end

        @testset "combining marks have no width of their own" begin
            # Combining acute accent and combining diaeresis.
            for char in chars(0x0301, 0x0308)
                @test !is_visible(char)
            end
        end

        @testset "default ignorable characters are not visible" begin
            # Variation selectors 1 and 16, the Hangul fillers, the soft hyphen.
            for char in chars(0xFE00, 0xFE0F, 0x115F, 0x1160, 0x3164, 0xFFA0, 0x00AD)
                @test !is_visible(char)
            end
        end

        @testset "unassigned code points are not visible" begin
            @test !is_visible(Char(0x0378))
        end
    end

    @testset "codepoint_label" begin
        @testset "at least four digits, in upper case" begin
            @test codepoint_label('∈') == "U+2208"
            @test codepoint_label('π') == "U+03C0"
            @test codepoint_label('é') == "U+00E9"
            @test codepoint_label('ÿ') == "U+00FF"
            @test codepoint_label(Char(0x0080)) == "U+0080"
        end

        @testset "more digits when four are not enough" begin
            @test codepoint_label('😀') == "U+1F600"
            @test codepoint_label(Char(0x10FFFF)) == "U+10FFFF"
        end

        @testset "ASCII, and characters nobody can see, are made of ASCII" begin
            @test codepoint_label('a') == "U+0061"
            for char in chars(0xFEFF, 0x00A0, 0x0301, 0x3164)
                @test isascii(codepoint_label(char))
            end
            @test codepoint_label(Char(0xFEFF)) == "U+FEFF"
        end
    end
end
