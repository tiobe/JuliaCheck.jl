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
        return Analysis.run_analysis(source, Analysis.Check[Check()])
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

    @testset "both problems in the same statement are reported" begin
        text = "module M\nexport b, a\nend\n"
        @test positions(text) == [(2, 11), (2, 11)]
    end

    @testset "an export that is not in a module" begin
        @test positions("export a, b\n") == [(1, 11)]
    end
end
