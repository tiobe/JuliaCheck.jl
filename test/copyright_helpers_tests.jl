@testitem "Copyright helpers" begin
    using JuliaSyntax: SyntaxNode, parseall
    using .JuliaCheck.CopyrightHelpers: COPYRIGHT_MARKERS, read_company_names, leading_comments
    using .JuliaCheck.CopyrightHelpers: first_code_start, has_copyright_marker, names_owner

    parse_text(text) = parseall(SyntaxNode, text; filename="test_file.jl")
    texts(text) = [c.text for c in leading_comments(parse_text(text))]

    @testset "has_copyright_marker" begin
        @test COPYRIGHT_MARKERS == ("©", "(c)", "copyright")
        for text in ("Copyright", "copyright", "COPYRIGHT", "(c)", "(C)", "©",
                "# Copyright (c) 2025, ACME", "All rights reserved. (C) ACME",
                "#=\n|  © 2025\n=#")
            @test has_copyright_marker(text)
        end
        for text in ("", "c", "(", "copy right", "Copy", "ACME", "a (b) c", "# Licence: MIT",
                "right")
            @test !has_copyright_marker(text)
        end
    end

    @testset "names_owner" begin
        owners = ["Foobar Systems B.V.", "ACME"]
        @test names_owner("Copyright 2025 Foobar Systems B.V.", owners)
        @test names_owner("Copyright 2025 acme", owners)
        @test names_owner("copyright 2025 foobar systems b.v.", owners)
        @test names_owner("Copyright 2025 ACME Inc.", owners)
        @test names_owner("Copyright 2025 ÅCME", ["åcme"])
        # The name must be in the text as it is: a part of it is not enough.
        @test !names_owner("Copyright 2025 Foobar", owners)
        @test !names_owner("Copyright 2025 Foobar  Systems B.V.", owners[1:1])
        @test !names_owner("Copyright 2025", owners)
        @test !names_owner("", owners)
        # No names, no owner.
        @test !names_owner("Copyright 2025 ACME", String[])
        @test !names_owner("Copyright 2025 ACME", SubString[])
        # SubStrings, as the text of a comment is.
        @test names_owner(SubString("xx ACME yy", 4), [SubString("ACME")])
    end

    @testset "leading_comments" begin
        @test texts("") == []
        @test texts("\n\n") == []
        @test texts("x = 1\n") == []
        @test texts("# a\nx = 1\n") == ["# a"]
        @test texts("# a\n# b\nx = 1\n") == ["# a", "# b"]
        # Blank lines and indentation do not end them.
        @test texts("\n  # a\n\n\n# b\n\nx = 1\n") == ["# a", "# b"]
        @test texts("#=\nblock\n=#\n# line\nx = 1\n") == ["#=\nblock\n=#", "# line"]
        # A shebang is a comment.
        @test texts("#!/usr/bin/env julia\n# a\nx = 1\n") == ["#!/usr/bin/env julia", "# a"]
        # Only a comment, with no line break at the end.
        @test texts("# a") == ["# a"]
        # Code ends them: comments after it are not leading.
        @test texts("# a\nx = 1\n# b\n") == ["# a"]
        @test texts("x = 1 # a\n") == []
        @test texts("module A\n# b\nend\n") == []
        # So does a docstring.
        @test texts("# a\n\"\"\"doc\"\"\"\nf() = 1\n# b\n") == ["# a"]
        # The ranges are the places of the comments in the text. A range of a syntax tree
        # ends on the last byte of the comment, so it is cut from the bytes.
        slice(text, range) = String(codeunits(text)[range])
        text = "\n  # a\n\n#= b =#\nx = 1\n"
        found = leading_comments(parse_text(text))
        @test [slice(text, c.range) for c in found] == ["# a", "#= b =#"]
        # With a byte order mark and multi-byte characters before and in the comments.
        text = "\ufeff# é日🙂\n# ü\nx = 1\n"
        found = leading_comments(parse_text(text))
        @test [slice(text, c.range) for c in found] == ["# é日🙂", "# ü"]
        @test [c.text for c in found] == ["# é日🙂", "# ü"]
    end

    @testset "first_code_start" begin
        @test isnothing(first_code_start(parse_text("")))
        @test isnothing(first_code_start(parse_text("\n \n")))
        @test isnothing(first_code_start(parse_text("# a\n#= b =#\n")))
        @test first_code_start(parse_text("x = 1\n")) == 1
        @test first_code_start(parse_text("\n\n  x = 1\n")) == 5
        @test first_code_start(parse_text("# a\n\nmodule A\nend\n")) == 6
        @test first_code_start(parse_text("\"\"\"doc\"\"\"\nf() = 1\n")) == 1
        # The byte, not the character: `é` has two bytes.
        @test first_code_start(parse_text("# é\nx = 1\n")) == 6
    end

    @testset "read_company_names" begin
        mktempdir() do dir
            file = joinpath(dir, "names.txt")
            write(file, "Foobar Systems B.V.\nACME\n")
            @test read_company_names(file) == ["Foobar Systems B.V.", "ACME"]
            # No final line break, blank lines, white space and CRLF.
            write(file, "\n  Foobar Systems B.V. \t\r\n\r\n\n ACME, Inc.")
            @test read_company_names(file) == ["Foobar Systems B.V.", "ACME, Inc."]
            # A byte order mark is not part of the first name.
            write(file, "\ufeffFoobar Systems B.V.\nACME\n")
            @test read_company_names(file) == ["Foobar Systems B.V.", "ACME"]
            # Case and the spaces inside a name are kept.
            write(file, "Ünïcödé  B.V.\nacme\n")
            @test read_company_names(file) == ["Ünïcödé  B.V.", "acme"]
            # Nothing in the file, nothing from it.
            write(file, "")
            @test read_company_names(file) == []
            write(file, " \n\r\n\t\n")
            @test read_company_names(file) == []
            # What cannot be read is an error that says which path.
            for path in (joinpath(dir, "missing.txt"), dir)
                error = try; read_company_names(path); catch err; err; end
                @test error isa ArgumentError
                @test occursin("'$path' is not a file", error.msg)
            end
        end
    end
end
