@testitem "A plain alias is not told to be written in upper case" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    function casing(code::String)::Vector{String}
        checks = Analysis.AbstractCheck[Analysis.GlobalVariablesUpperSnakeCase.Check()]
        return [code[v.bufferrange] for v in Analysis.run_analysis(SourceFile(code), checks)]
    end

    for code in (
        "const PackageSpec = Pkg.Types.PackageSpec", "const Artifacts = PkgArtifacts",
        "const getproperty = getfield", "const plus = Base.:+", "global const alias = other",
        "const global alias = other",
    )
        @test isempty(casing(code))
    end

    for code in (
        "const sorter = InsertionSortAlg()", "const empty_value = nothing",
        "const limit = Base.Inf", "const width::Int = other_width", "const size = 10",
        "const size = sizes[1]", "const size = -other_size", "alias = other", "global alias = other",
    )
        @test length(casing(code)) == 1
    end

    # A tuple of names is not an alias, as before.
    @test casing("const first_one, second_one = a, b") == ["first_one", "second_one"]
end
