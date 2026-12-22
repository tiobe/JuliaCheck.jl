@testitem "An outer constructor is not told to be written in lower case" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    function casing(code::String)::Vector{String}
        checks = Analysis.Check[Analysis.FunctionIdentifiersInLowerSnakeCase.Check()]
        return [code[v.bufferrange] for v in Analysis.run_analysis(SourceFile(code), checks)]
    end

    for code in (
        "struct Point end\nPoint(x) = Point()",
        "Point(x) = 1\nstruct Point end",
        "abstract type Shape end\nfunction Shape(x)\n    return x\nend",
        "primitive type Octet 8 end\nOctet(x) = x",
        "const Points = Vector{Int}\nPoints(x) = x",
        "function String(v::Vector{UInt8})\n    return v\nend",
        "UnitRange{T}(r) where {T} = r",
        "function Wrapper{T}(x::T) where {T}\n    return x\nend",
    )
        @test isempty(casing(code))
    end

    for code in (
        "MakePoint() = 1",
        "struct Point end\nPoints() = 1",
        "function Make(x::Vector{T}) where {T}\n    return x\nend",
    )
        @test length(casing(code)) == 1
    end
end
