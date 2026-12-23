using TestItems: @testitem

@testitem "An anonymous function written with an arrow has a scope of its own" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    "The text that the rule about the names of globals reports in `code`."
    function reported(code::String)::Vector{String}
        check = Analysis.GlobalVariablesUpperSnakeCase.Check()
        violations = Analysis.run_analysis(SourceFile(code), Analysis.AbstractCheck[check])
        return [code[v.bufferrange] for v in violations]
    end

    @test isempty(reported("map(x -> begin\n    temp = x + 1\n    temp\nend, DATA)"))
    @test isempty(reported("g(a -> (lower = a))"))
    @test isempty(reported("g(() -> begin\n    lower = 1\nend)"))
    @test isempty(reported("g((a, b; c) -> (a = b))"))
    # The scope ends with the function: what comes after it is global again.
    @test reported("g(x -> x)\nlower = 1") == ["lower"]
    # A statement that declares a global does not make the variables of a scope in it global.
    @test reported("const R = map(x -> begin\n    temp = x\nend, DATA)") == []
    @test reported("const R = let\n    temp = 1\nend") == []
    @test reported("lower = map(x -> (temp = x), DATA)") == ["lower"]
    @test reported("global lower = map(x -> (temp = x), DATA)") == ["lower"]
end

@testitem "A macro call opens a scope, unless the macro is known not to" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    function reports(check::Analysis.AbstractCheck, code::String)::Vector{String}
        violations = Analysis.run_analysis(SourceFile(code), Analysis.AbstractCheck[check])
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
