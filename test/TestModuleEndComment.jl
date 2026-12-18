@testitem "ModuleEndComment.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.ModuleEndComment: Check

    function violations(text)
        source = SourceFile(text; filename="Foo.jl")

        return Analysis.run_analysis(source, Analysis.Check[Check()])
    end

    @testset "UTF-8 content before end without trailing newline" begin
        @test isempty(violations("module Foo\n    αβγδεζηθ = 1\nend # Foo"))
        @test length(violations("module Foo\n    αβγδεζηθ = 1\nend # α")) == 1
        @test length(violations("module Foo\n    αβγδεζηθ = 1\nend")) == 1
    end
end
