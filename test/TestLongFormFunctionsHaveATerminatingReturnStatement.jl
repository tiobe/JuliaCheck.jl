@testitem "LongFormFunctionsHaveATerminatingReturnStatement.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.LongFormFunctionsHaveATerminatingReturnStatement: Check

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")

        return Analysis.run_analysis(source, Analysis.Check[Check()])
    end

    @testset "if/elseif without else branch" begin
        @test length(violations("""
            function foo(x)
                if x > 0
                    return 1
                end
            end
            """)) == 1

        @test length(violations("""
            function bar(x)
                if x > 0
                    return 1
                elseif x < 0
                    return -1
                end
            end
            """)) == 1
    end

    @testset "if/elseif with else branch returning" begin
        @test isempty(violations("""
            function baz(x)
                if x > 0
                    return 1
                elseif x < 0
                    return -1
                else
                    return 0
                end
            end
            """))
    end
end
