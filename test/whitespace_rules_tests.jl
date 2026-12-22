# The line endings are written here, as Git would normalise the ones of a fixture file.
@testitem "NewlineAtFileEnd.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.NewlineAtFileEnd: Check

    function lines(text)
        source = SourceFile(text; filename="test_file.jl")
        return [v.linepos[1] for v in Analysis.run_analysis(source, Analysis.Check[Check()])]
    end

    # The line numbers count `\n` only: a file with `\r` alone is one line.
    for (newline, blank) in [("\n", 2), ("\r\n", 2), ("\r", 1)]
        @test lines("x = 1$newline") == []
        @test lines(newline) == []
        @test lines("x = 1$newline$newline") == [blank]
        @test lines("x = 1$newline \t$newline$newline") == [blank]
        @test lines("$newline$newline") == [blank]
    end
    @test lines("") == []
    @test lines("x = 1") == [1]
    @test lines("x = 1\n\n  ") == [3] # Missing newline: the only report
end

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
