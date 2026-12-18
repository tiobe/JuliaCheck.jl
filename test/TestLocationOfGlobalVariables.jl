@testitem "LocationOfGlobalVariables.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.LocationOfGlobalVariables: Check

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")

        return Analysis.run_analysis(source, Analysis.Check[Check()])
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
end
