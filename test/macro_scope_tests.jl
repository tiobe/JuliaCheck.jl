@testitem "A macro call opens a scope, unless the macro is known not to" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    function reports(check::Analysis.Check, code::String)::Vector{String}
        violations = Analysis.run_analysis(SourceFile(code), Analysis.Check[check])
        return [code[v.bufferrange] for v in violations]
    end
    casing(code) = reports(Analysis.GlobalVariablesUpperSnakeCase.Check(), code)

    for code in (
        "@testset \"points\" begin\n    origin = 1\nend",
        "@testitem \"points\" begin\n    origin = 1\nend",
        "@my_macro begin\n    origin = 1\nend",
        "@test 1.0 ≈ 1.01 rtol=0.1",
        "@enum Fruit apple=1 banana=2",
        "Allocs.@profile sample_rate=1 f()",
    )
        @test isempty(casing(code))
    end

    # These macros leave the variable where it is.
    for code in (
        "@static if true\n    origin = 1\nend",
        "@inbounds origin = 1",
        "@time origin = 1",
        "Base.@elapsed origin = 1",
        "@static begin\n    @inbounds origin = 1\nend",
    )
        @test casing(code) == ["origin"]
    end

    # What follows the macro is global again.
    @test casing("@testset begin\n    a = 1\nend\norigin = 2") == ["origin"]

    types = Analysis.VariablesHaveFixedTypes.Check()
    @test isempty(reports(types, "@profile sample_rate=1.0 f()\n@profile sample_rate=1 f()"))

    keyword = Analysis.NoGlobalKeywordInGlobalScope.Check()
    @test !isempty(reports(keyword, "@static if true\n    global origin = 1\nend"))
    @test isempty(reports(keyword, "@testset begin\n    global origin = 1\nend"))
end
