@testitem "Function name helpers" begin
    using JuliaSyntax: SyntaxNode, SourceFile, parseall
    using JuliaCheck: Analysis, FunctionNameHelpers

    imported(code) = FunctionNameHelpers.imported_names(
        parseall(SyntaxNode, code; ignore_warnings=true))

    @test imported("import Base: show, size") == Set(["show", "size"])
    @test imported("import Base.show, M.area") == Set(["show", "area"])
    @test imported("import M: a as b, +\nimport M.c as d") == Set(["b", "+", "d"])
    @test imported("module N\nimport ..M: f\nimport Base.:(==)\nend") == Set(["f", "=="])
    @test isempty(imported("using Base: show\nusing M"))

    function reports(check, code::String)::Vector{String}
        violations = Analysis.run_analysis(SourceFile(code), Analysis.Check[check])
        return [code[v.bufferrange] for v in violations]
    end
    underscore(code) = reports(Analysis.UnderscorePrefixForPrivateFunctions.Check(),
        "module M\n$code\nend")

    for code in (
        "import Base: show\nshow(io) = 1", "import Base.show\nshow(io) = 1",
        "(~)(a) = a", "==(a, b) = true", "Base.:(==)(a, b) = true", "Base.:(+)(a, b) = a",
        "struct Point end\nPoint(x) = Point()", "String(x) = x", "Wrapper{T}(x) where {T} = x",
    )
        @test isempty(underscore(code))
    end
    # A word that is an operator can have an underscore.
    @test underscore("in(x, c) = true") == ["in"]
    @test underscore("area(x) = x") == ["area"]

    casing = Analysis.FunctionIdentifiersInLowerSnakeCase.Check()
    @test isempty(reports(casing, "import Base: IteratorSize\nIteratorSize(x) = 1"))
end
