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
