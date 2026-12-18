using TestItems: @testitem

@testitem "Blank lines and trimmed lines" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: LineHelpers
    using .LineHelpers: is_blank_line, trimmed_line_range

    source = SourceFile("a = 1\n\n   \n\t b  \r\n  é = 2  \nlast")
    text(line_nr) = source.code[trimmed_line_range(source, line_nr)]

    # The range holds the code of the line: no indentation, no trailing whitespace, no
    # line terminator.
    @test text(1) == "a = 1"
    @test text(4) == "b"
    @test text(5) == "é = 2"
    @test text(6) == "last"
    @test trimmed_line_range(source, 1) == 1:5

    # A line that ends in a character of two, three or four bytes: the range ends on the
    # first byte of that character, so it can index the text, and it covers the whole text.
    unicode = SourceFile("x = café\n  日本語  \r\n\t# 🙂\nlast é")
    for (line_nr, line) in ((1, "x = café"), (2, "日本語"), (3, "# 🙂"), (4, "last é"))
        range = trimmed_line_range(unicode, line_nr)
        @test unicode.code[range] == line
        @test isvalid(unicode.code, last(range))
        @test nextind(unicode.code, last(range)) == first(range) + ncodeunits(line)
    end

    # An empty line, a line with whitespace only, and a line that has a terminator only.
    for line_nr in (2, 3)
        @test isempty(trimmed_line_range(source, line_nr))
        @test is_blank_line(source, line_nr)
    end
    for line_nr in (1, 4, 5, 6)
        @test !is_blank_line(source, line_nr)
    end
end

@testitem "Statements and their lines" begin
    using JuliaSyntax: SyntaxNode, children, kind, parseall, @K_str
    using JuliaCheck: SyntaxNodeHelpers
    using .SyntaxNodeHelpers: spans_lines, unwrap_statement

    statement(code::String) = first(children(parseall(SyntaxNode, code)))
    unwrapped_kind(code::String) = kind(unwrap_statement(statement(code)))

    # A docstring, macro calls and the call of a `do` block are looked through.
    @test unwrapped_kind("function f()\nend") == K"function"
    @test unwrapped_kind("\"\"\"doc\"\"\"\nfunction f()\nend") == K"function"
    @test unwrapped_kind("@inline function f()\nend") == K"function"
    @test unwrapped_kind("\"doc\"\n@inline function f()\nend") == K"function"
    @test unwrapped_kind("@sync begin\n    run()\nend") == K"block"
    @test unwrapped_kind("foreach(items) do item\n    run(item)\nend") == K"do"
    @test unwrapped_kind("@testset \"t\" for i in 1:3\n    run(i)\nend") == K"for"
    @test unwrapped_kind("@show x") == K"Identifier"

    # Any other statement is returned as it is.
    for code in ("x = 1", "run(item)", "foreach(items, other)")
        node = statement(code)
        @test unwrap_statement(node) === node
    end

    @test !spans_lines(statement("x = 1"))
    @test !spans_lines(statement("if a b end"))
    @test spans_lines(statement("if a\n    b\nend"))
    @test spans_lines(statement("f(a,\n  b)"))
end
