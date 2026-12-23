#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files. The reason for this is to more easily insert non-standard line endings and
non-ASCII characters, and to check the exact byte ranges.
=#
@testitem "ModuleSingleExportLine.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.ModuleSingleExportLine: Check

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])
    end
    positions(text) = [v.linepos for v in violations(text)]
    # The text each violation underlines.
    function underlined(text)
        return [text[v.bufferrange] for v in violations(text)]
    end

    @testset "line terminators do not matter" begin
        for eol in ("\n", "\r\n")
            text = join(["module M", "export", "    a, b,", "    c", "end", ""], eol)
            @test positions(text) == [(3, 8)]
            @test underlined(text) == ["b"]
        end
    end

    @testset "non-ASCII identifiers" begin
        # Columns count characters, byte ranges count bytes.
        text = "module M\nexport café, naïve\nend\n"
        @test positions(text) == [(2, 14)]
        @test underlined(text) == ["naïve"]

        text = "module M\nexport école,\n    über\nend\n"
        @test isempty(violations(text))

        text = "module M\nexport\n    über,\n    école\nend\n"
        @test positions(text) == [(4, 5)]
        @test underlined(text) == ["école"]
    end

    @testset "accents are ignored for the order" begin
        # é would sort after "f" if accents were not ignored.
        @test isempty(violations("module M\nexport\n    école,\n    foo\nend\n"))
        @test isempty(violations("module M\nexport\n    cafe,\n    café,\n    cafetière\nend\n"))
        text = "module M\nexport\n    foo,\n    école\nend\n"
        @test positions(text) == [(4, 5)]
    end

    @testset "a macro includes its @" begin
        text = "module M\nexport a, @b\nend\n"
        @test positions(text) == [(2, 11)]
        @test underlined(text) == ["@b"]

        text = "module M\nexport\n    @b,\n    a\nend\n"
        @test positions(text) == [(4, 5)]
        @test underlined(text) == ["a"]

        text = "module M\nexport\n    b,\n    @a\nend\n"
        @test positions(text) == [(4, 5)]
        @test underlined(text) == ["@a"]
    end

    @testset "an interpolation has no name to order, but it takes a line" begin
        text = "module M\nexport\n    b,\n    \$x,\n    c\nend\n"
        @test isempty(violations(text))

        text = "module M\nexport a, \$x\nend\n"
        @test positions(text) == [(2, 11)]
        @test underlined(text) == ["\$x"]

        text = "module M\nexport\n    c,\n    \$x,\n    a\nend\n"
        @test positions(text) == [(5, 5)]
        @test underlined(text) == ["a"]
    end

    @testset "var is ordered by its name" begin
        @test isempty(violations("module M\nexport\n    var\"a b\",\n    b\nend\n"))
        text = "module M\nexport\n    var\"c\",\n    a\nend\n"
        @test positions(text) == [(4, 5)]
        @test underlined(text) == ["a"]
    end

    @testset "both problems in the same statement are reported" begin
        text = "module M\nexport b, a\nend\n"
        @test positions(text) == [(2, 11), (2, 11)]
    end

    @testset "the order is checked across the export statements of a module" begin
        text = "module M\nexport b\nexport a\nend\n"
        @test positions(text) == [(3, 8)]
        @test underlined(text) == ["a"]

        text = "module M\nexport\n    a,\n    c\nexport b\nend\n"
        @test positions(text) == [(5, 8)]
        @test underlined(text) == ["b"]

        # In order across the statements: only the two names sharing a line are reported.
        text = "module M\nexport a\nexport b, c\nexport d\nend\n"
        @test positions(text) == [(3, 11)]
        @test underlined(text) == ["c"]
        @test isempty(violations("module M\nexport a\nexport\n    b,\n    c\nexport d\nend\n"))
    end

    @testset "export statements that share a line" begin
        text = "module M\nexport a; export b\nend\n"
        @test positions(text) == [(2, 18)]
        @test underlined(text) == ["b"]

        # The report goes from the second identifier to the last one on the line.
        text = "module M\nexport a; export b; export c\nend\n"
        @test positions(text) == [(2, 18)]
        @test underlined(text) == ["b; export c"]

        text = "module M\nexport a, b; export c\nend\n"
        @test positions(text) == [(2, 11)]
        @test underlined(text) == ["b; export c"]

        @test isempty(violations("module M\nexport a;\nexport b\nend\n"))
    end

    @testset "only the first identifier out of order of a module is reported" begin
        text = "module M\nexport c\nexport b\nexport a\nend\n"
        @test positions(text) == [(3, 8)]
        text = "module M\nexport\n    c,\n    b,\n    a\nexport z\nexport y\nend\n"
        @test positions(text) == [(4, 5)]
    end

    @testset "a nested module has a list of its own" begin
        text = "module Outer\nexport z\nmodule Inner\nexport a\nend\nexport zz\nend\n"
        @test isempty(violations(text))

        text = "module Outer\nexport b\nmodule Inner\nexport z\nexport y\nend\nexport a\nend\n"
        @test sort(positions(text)) == [(5, 8), (7, 8)]
    end

    @testset "an empty module, or one without exports, is fine" begin
        @test isempty(violations("module M\nend\n"))
        @test isempty(violations("module M\nf() = 1\nend\n"))
    end

    @testset "only the exports in the body of a module are checked" begin
        # An export inside an if or a begin block is not: the other module-* rules look at
        # the statements of the module body only, too.
        @test isempty(violations("module M\nif true\n    export b, a\nend\nend\n"))
        @test isempty(violations("module M\nbegin\n    export b, a\nend\nend\n"))
        @test isempty(violations("module M\n@static if true\n    export b, a\nend\nend\n"))
    end

    @testset "an export that is not in a module is not checked" begin
        # As for the other module-* rules.
        @test isempty(violations("export b, a\n"))
    end
end
