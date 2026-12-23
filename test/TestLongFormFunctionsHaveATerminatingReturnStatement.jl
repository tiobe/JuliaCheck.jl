@testitem "LongFormFunctionsHaveATerminatingReturnStatement.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.LongFormFunctionsHaveATerminatingReturnStatement: Check

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")

        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])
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

    function reports(body)
        return length(violations("function f(x)\n$body\nend\n"))
    end

    @testset "a return inside the last statement" begin
        for body in [
                "@inbounds return x[1]",
                "@inbounds begin\n return x[1]\n end",
                "Base.@inbounds return x[1]",
                "begin\n return x\n end",
                "let y = x\n return y\n end",
                "x > 0 ? (return 1) : (return 2)",
                "try\n return x\n catch\n return 0\n end",
                "try\n return x\n finally\n close(x)\n end",
                "try\n g(x)\n finally\n return 0\n end",
                "try\n g(x)\n catch\n return 0\n else\n return 1\n end",
                "while true\n x > 0 && return x\n x += 1\n end",
                "while true\n for y in x\n break\n end\n return x\n end",
            ]
            @test reports(body) == 0
        end
    end

    @testset "a way through the last statement without a return" begin
        for body in [
                "@inbounds x[1]",
                "@async begin\n return 1\n end",
                "Threads.@spawn return x",
                "let y = x\n y\n end",
                "x > 0 ? (return 1) : 2",
                "x && return 1",
                "try\n return x\n catch\n g(x)\n end",
                "try\n g(x)\n catch\n return 0\n end",
                "try\n g(x)\n finally\n close(x)\n end",
                "lock(x) do\n return 1\n end",
                "while x > 0\n return x\n end",
                "while true\n x > 0 && break\n return x\n end",
                "while true\n g(() -> return 1)\n end",
            ]
            @test reports(body) == 1
        end
    end

    @testset "a way through the last statement that throws" begin
        for body in [
                "throw(ArgumentError(\"no\"))",
                "error(\"not implemented\")",
                "Base.error(\"no\")",
                "@noinline throw(x)",
                "if x > 0\n return x\n else\n error(\"no\")\n end",
                "try\n return x\n catch\n rethrow()\n end",
            ]
            @test reports(body) == 0
        end
        for body in [
                "x > 0 || error(\"no\")",
                "if x > 0\n error(\"no\")\n end",
                "log.error(x)",
                "throw_if_negative(x)",
                "@error \"no\"",
            ]
            @test reports(body) == 1
        end
    end
end
