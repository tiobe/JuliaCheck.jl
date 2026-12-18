@testitem "DoNotChangeGeneratedIndices.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.DoNotChangeGeneratedIndices: Check

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")

        return Analysis.run_analysis(source, Analysis.Check[Check()])
    end

    @testset "modifications in else, elseif, and catch branches" begin
        @test length(violations("""
            for i in 1:10
                if i == 1
                    println(i)
                else
                    i = 2
                end
            end
            """)) == 1

        @test length(violations("""
            for i in 1:10
                if i == 1
                    println(i)
                elseif i == 2
                    i = 3
                end
            end
            """)) == 1

        @test length(violations("""
            for i in 1:10
                try
                    println(i)
                catch
                    i = 4
                end
            end
            """)) == 1
    end
end
