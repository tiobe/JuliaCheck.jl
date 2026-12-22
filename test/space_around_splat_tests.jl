@testitem "No spaces are asked around a splat" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.SpaceAroundBinaryInfixOperators: Check

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.Check[Check()])
    end

    for text in ["f(a...)", "g(x...) = 1", "v = [a...; b]", "t = (a..., b...)", "f(; k...)",
            "function f(first, rest...)\nend", "f((a .+ b)...)"]
        @test isempty(violations(text))
    end
    # The operators in what is splatted are still checked.
    @test length(violations("f((a+b)...)")) == 1
end
