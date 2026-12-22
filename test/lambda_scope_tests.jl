using TestItems: @testitem

@testitem "An anonymous function written with an arrow has a scope of its own" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    "The text that the rule about the names of globals reports in `code`."
    function reported(code::String)::Vector{String}
        check = Analysis.GlobalVariablesUpperSnakeCase.Check()
        violations = Analysis.run_analysis(SourceFile(code), Analysis.Check[check])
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
