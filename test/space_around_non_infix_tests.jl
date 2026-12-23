@testitem "Spaces are not asked around an operator without operands, or a macro option" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    function reports(code::String)::Int
        checks = Analysis.AbstractCheck[Analysis.SpaceAroundBinaryInfixOperators.Check()]
        return length(Analysis.run_analysis(SourceFile(code), checks))
    end

    for code in (
        "r = reduce(&, [true, false])", "(&)(a::Bool, b::Bool) = a", "y = [&, |]",
        "b = @benchmarkable f(\$(x))", "ccall(f, Cvoid, (Ptr{Int},), &x)",
        "@test x ≈ y atol=1e-8", "@testset verbose=true \"name\" begin\nend",
        "@enum Fruit apple=1 banana=2", "Profile.@profile sample_rate=1 f()",
    )
        @test reports(code) == 0
    end

    for code in (
        "a&b", "@inbounds x[i]=v", "@time result=f()", "@time \"label\" result=f()",
        "@async result=f()", "@allowscalar a x[1]=2",
    )
        @test reports(code) == 1
    end
    @test reports("let from=0, to=2100\nend") == 2
    # The comparison in the first argument of a macro is still checked.
    @test reports("@test x==y atol=1e-8") == 1
end
