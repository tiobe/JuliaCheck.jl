using TestItems: @testitem

@testitem "Name of a function" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using JuliaCheck: Properties
    using .Properties: get_func_name

    "The name of the function or macro in `code`, or `nothing` when it has none."
    function name_of(code::String)::Union{String, Nothing}
        name = get_func_name(parsestmt(SyntaxNode, code))
        return isnothing(name) ? nothing : string(name)
    end

    @testset "functions and macros with a name" begin
        @test name_of("function f(x) x end") == "f"
        @test name_of("f(x) = x") == "f"
        @test name_of("function f(x)::Int x end") == "f"
        @test name_of("function f(x) where {T} x end") == "f"
        @test name_of("function f(x)::Int where {T} x end") == "f"
        @test name_of("function stub end") == "stub"
        @test name_of("macro log(x) end") == "log"
        # The name of a function of another module is the one after the dot.
        @test name_of("function Base.show(io, x) end") == "show"
        @test name_of("Base.show(io, x) = 1") == "show"
        # However many modules qualify it.
        @test name_of("function Base.Iterators.fill!(v) end") == "fill!"
        @test name_of("A.B.C.f(x) = 1") == "f"
        @test name_of("function A.B.f(x)::Int where {T} end") == "f"
        @test name_of("A.B.Foo{T}(x) where T = 1") == "Foo"
        @test name_of("macro A.B.log(x) end") == "log"
        # An outer constructor is a function of the name of its type.
        @test name_of("function Foo{T}(x) where T x end") == "Foo"
        @test name_of("Foo{T}(x) where T = 1") == "Foo"
    end

    @testset "methods of an operator" begin
        @test name_of("function +(a, b) a end") == "+"
        @test name_of("function Base.:(+)(a, b) a end") == "+"
        @test name_of("function Base.Iterators.:+(a, b) a end") == "+"
        @test name_of("Base.Iterators.:(==)(a, b) = true") == "=="
        # The tokens of these operators are not identifiers, but the name is what is redefined.
        @test name_of("function (&)(a, b) a end") == "&"
        @test name_of("(:)(a, b) = a") == ":"
        @test name_of("function (\$)(a, b) a end") == "\$"
    end

    @testset "methods of a callable object have no name" begin
        # The type and the receiver variable are not the name of the method: the object is
        # called, so `Foo`, `Self` and `Type` below are what comes before the parenthesis.
        @test isnothing(name_of("function (::Foo)(x) x end"))
        @test isnothing(name_of("(::Foo)(x, y) = x"))
        @test isnothing(name_of("function (f::Foo)(x) x end"))
        @test isnothing(name_of("function (Self::Foo)(x) x end"))
        @test isnothing(name_of("function (obj::Bar{T})(x) where {T} x end"))
        @test isnothing(name_of("function (f::Foo)(x)::Int x end"))
        # A method that makes an object of a type that is a parameter has no name either.
        @test isnothing(name_of("function (::Type{T})(x) where {T} x end"))
        @test isnothing(name_of("(::Type{T})(x::Int) where {T<:Integer} = T(x)"))
        @test isnothing(name_of("function (NT::Type{NamedTuple{names}})(itr) where {names} 1 end"))
    end

    @testset "anonymous functions in the long form have no name" begin
        # What comes first in the signature is the first parameter, `x` and `Bad` below, and
        # not the name of a function.
        @test isnothing(name_of("function (x) x end"))
        @test isnothing(name_of("function (Bad, y) y end"))
        @test isnothing(name_of("function (x; k = 1) x end"))
        @test isnothing(name_of("function (x::Int)::Int x end"))
        @test isnothing(name_of("function (x::T) where {T} x end"))
        @test isnothing(name_of("function () 1 end"))
        # A function of a name that has such a parameter keeps its name.
        @test name_of("function f(x) x end") == "f"
        @test name_of("function f(x; k = 1) x end") == "f"
    end
end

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
        violations = Analysis.run_analysis(SourceFile(code), Analysis.AbstractCheck[check])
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

@testitem "An outer constructor is not told to be written in lower case" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    function casing(code::String)::Vector{String}
        checks = Analysis.AbstractCheck[Analysis.FunctionIdentifiersInLowerSnakeCase.Check()]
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
