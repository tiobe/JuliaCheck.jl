@testitem "LocationOfGlobalVariables.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.LocationOfGlobalVariables: Check

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")

        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])
    end

    @testset "reports misplaced global once even after multiple statements" begin
        @test length(violations("""
            module Foo
                function f()
                    return 1
                end
                function g()
                    return 2
                end
                const BAR = 4
            end
            """)) == 1
    end

    "The lines of the violations of the code."
    lines(text) = [v.linepos[1] for v in violations(text)]
    "The text that each violation covers."
    function covered(text)
        return [String(codeunits(text)[v.bufferrange]) for v in violations(text)]
    end

    @testset "a public statement can come before a global, as an export can" begin
        code = """
            module Foo
                export f
                public g
                const FIRST = 1
                h() = 2
                public i
                const SECOND = 3
            end
            """
        @test lines(code) == [7]
    end

    @testset "each misplaced global is reported once, whatever comes before it" begin
        # The code between the globals counts for the second one as well.
        code = """
            module Foo
                function f()
                    return 1
                end
                function g()
                    return 2
                end
                const FIRST = 1
                function h()
                    return 3
                end
                const SECOND = 2
            end
            """
        @test lines(code) == [8, 12]
        @test covered(code) == ["const FIRST = 1", "const SECOND = 2"]

        # After a documented function, a struct and an abstract type.
        @test lines("""
            module Foo
                \"\"\"
                Documented function.
                \"\"\"
                function f()
                    return 1
                end
                struct Point
                    x::Int
                end
                abstract type Shape end
                const LATE = 1
            end
            """) == [12]
    end

    @testset "a global at the top level of a file" begin
        @test lines("""
            function f()
                return 1
            end
            function g()
                return 2
            end
            const LATE = 1
            """) == [7]
    end

    @testset "each module is looked at on its own" begin
        @test lines("""
            module Outer
                function f()
                    return 1
                end
                module Inner
                    function g()
                        return 2
                    end
                    const IN_INNER = 1
                end
                const IN_OUTER = 2
            end
            """) == [9, 11]
    end

    @testset "global const and const global are one declaration" begin
        @test lines("""
            module Foo
                function f()
                    return 1
                end
                function g()
                    return 2
                end
                global const A = 1
                const global B = 2
            end
            """) == [8, 9]
    end

    @testset "imports, exports and globals can come first" begin
        @test isempty(violations("""
            module Foo
                using Statistics
                import Base: show
                export A
                global B = 1
                \"\"\"
                A documented constant.
                \"\"\"
                const A = 2
                const C = 3
            end
            """))
        # Also when the docstring is in front of an import.
        @test isempty(violations("""
            module Foo
                \"\"\"
                A documented export.
                \"\"\"
                export A
                const A = 2
            end
            """))
    end
end
