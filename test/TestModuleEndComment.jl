@testitem "ModuleEndComment.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.ModuleEndComment: Check

    function violations(text)
        source = SourceFile(text; filename="Foo.jl")

        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])
    end

    # The message of a module without a comment after its `end`, and the message of a
    # comment that does not have the name of the module.
    missing_comment = "Missing end module comment"
    wrong_comment = Analysis.synopsis(Check())
    "The messages of the violations in `text`."
    messages(text) = [v.msg for v in violations(text)]
    "The line of each of the violations in `text`."
    lines(text) = [v.linepos[1] for v in violations(text)]

    @testset "UTF-8 content before end without trailing newline" begin
        @test isempty(violations("module Foo\n    αβγδεζηθ = 1\nend # Foo"))
        @test messages("module Foo\n    αβγδεζηθ = 1\nend # α") == [wrong_comment]
        @test messages("module Foo\n    αβγδεζηθ = 1\nend") == [missing_comment]
        @test lines("module Foo\n    αβγδεζηθ = 1\nend") == [3]
    end

    @testset "UTF-8 content before end with trailing newline" begin
        @test isempty(violations("module Foo\n    αβγδεζηθ = 1\nend # Foo\n"))
        @test messages("module Foo\n    αβγδεζηθ = 1\nend # α\n") == [wrong_comment]
        # The violation is on `end`, whatever the length in bytes of the lines before it.
        text = "module Foo\n    αβγδεζηθ = 1\nend\n"
        violation = only(violations(text))
        @test violation.msg == missing_comment
        @test violation.linepos[1] == 3
        @test String(codeunits(text)[violation.bufferrange]) == "end"
        # More than one module in the file, with non-ASCII text before each `end`.
        text = "module A\n    αβ = 1\nend # A\nmodule B\n    γδ = 2\nend"
        @test messages(text) == [missing_comment]
        @test lines(text) == [6]
    end

    @testset "UTF-8 content in the comment" begin
        # The comment, or the last line of the file, ends in a character of more than one
        # byte, and there is no line break after it.
        @test isempty(violations("module Foo\nend # Fooéééé"))
        @test isempty(violations("module Foo\nend # Foo 日本語"))
        @test isempty(violations("module Foo\nend # Foo 🙂"))
        @test isempty(violations("module Foo\nend # Fooéééé\n"))
        @test messages("module Foo\nend # ééé") == [wrong_comment]
        @test messages("module Foo\nend # 🙂") == [wrong_comment]
        # The violation covers the comment, up to and including its last character.
        text = "module Foo\nend # ééé"
        violation = only(violations(text))
        @test text[violation.bufferrange] == "# ééé"
        @test violation.linepos == (2, 3)
    end

    @testset "UTF-8 module name" begin
        @test isempty(violations("module Café\nend # Café"))
        @test isempty(violations("module Café\nend # module Café\n"))
        @test messages("module Café\nend # Cafe") == [wrong_comment]
        @test messages("module Café\nend") == [missing_comment]
    end
end
