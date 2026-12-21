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

    @testset "if without else, then a return" begin
        # The last statement is the return, so the if is not looked at.
        @test isempty(violations("""
            function foo(x)
                if x > 0
                    return 1
                elseif x < 0
                    return -1
                end
                return 0
            end
            """))
    end

    @testset "if without else that is not the last statement" begin
        @test isempty(violations("""
            function foo(x)
                if x > 0
                    println("positive")
                end
                y = x + 1
                return y
            end
            """))
    end

    @testset "if without else after other code" begin
        @test length(violations("""
            function foo(x)
                y = x + 1
                if y > 1
                    return y
                end
            end
            """)) == 1
    end

    @testset "if without else inside a branch" begin
        # Inside the else branch.
        @test length(violations("""
            function foo(x)
                if x == 1
                    return 1
                else
                    if x == 2
                        return 2
                    end
                end
            end
            """)) == 1

        # Inside the first branch.
        @test length(violations("""
            function foo(x)
                if x > 0
                    if x == 1
                        return 1
                    end
                else
                    return 0
                end
            end
            """)) == 1

        # With an else in every if, nothing is reported.
        @test isempty(violations("""
            function foo(x)
                if x > 0
                    if x == 1
                        return 1
                    else
                        return 2
                    end
                else
                    return 0
                end
            end
            """))
    end

    @testset "the report is on the end of the function" begin
        found = violations("""
            function foo(x)
                if x > 0
                    return 1
                end
            end
            """)
        @test [v.linepos for v in found] == [(5, 1)]
    end
end
