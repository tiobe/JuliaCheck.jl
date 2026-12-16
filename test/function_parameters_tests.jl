using TestItems: @testitem

@testitem "Anonymous functions" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using JuliaCheck: Properties
    using .Properties: is_anonymous_function

    anonymous(code::String) = is_anonymous_function(parsestmt(SyntaxNode, code))

    # Both anonymous forms, with and without parameters, positional or keyword.
    @test anonymous("x -> x")
    @test anonymous("(x; k = 1) -> k")
    @test anonymous("() -> 1")
    @test anonymous("function (x) x end")
    @test anonymous("function (x; k = 1) k end")

    # The long form with a `where` clause, a return type, or both.
    @test anonymous("function (x = 1) where {T} x end")
    @test anonymous("function (x; k = 1) where {T} k end")
    @test anonymous("function (x = 1)::Int x end")
    @test anonymous("function (x = 1)::Int where {T} x end")

    # Functions with a name, in any form, and a macro.
    @test !anonymous("function f(x) x end")
    @test !anonymous("f(x) = x")
    @test !anonymous("function stub end")
    @test !anonymous("function Base.show(io, x) end")
    @test !anonymous("function (object::Printer)(x) x end")
    @test !anonymous("function (object::Printer)(x) where {T} x end")
    @test !anonymous("function f(x)::Int x end")
    @test !anonymous("function f(x)::Int where {T} x end")
    @test !anonymous("function f end")
    @test !anonymous("macro log(x) end")
    @test !anonymous("x = 1")
end

@testitem "Parameters of a function" begin
    using JuliaSyntax: SyntaxNode, parsestmt, sourcetext
    using JuliaCheck: Properties
    using .Properties: get_parameter_nodes

    # The text of a node can start with the whitespace before it, so it is stripped.
    function parameters(code::String)
        return strip.(sourcetext.(get_parameter_nodes(parsestmt(SyntaxNode, code))))
    end

    # Positional and keyword parameters come together, in the order of the source.
    @test parameters("function f(x, y = 2; k = 3) end") == ["x", "y = 2", "k = 3"]
    @test parameters("f(x, y = 2; k = 3) = x") == ["x", "y = 2", "k = 3"]
    @test parameters("macro m(x, y = 2) end") == ["x", "y = 2"]
    @test parameters("function f() end") == []

    # The same for an anonymous function, which has no name and no `call` node.
    @test parameters("(x, y = 2; k = 3) -> x") == ["x", "y = 2", "k = 3"]
    @test parameters("function (x, y = 2; k = 3) x end") == ["x", "y = 2", "k = 3"]
    @test parameters("function (x, y = 2; k = 3) where {T} x end") == ["x", "y = 2", "k = 3"]
    @test parameters("function (x, y = 2)::Int x end") == ["x", "y = 2"]
    @test parameters("function (x, y = 2; k = 3)::Int where {T} x end") == ["x", "y = 2", "k = 3"]
    @test parameters("(; k = 3) -> k") == ["k = 3"]
    @test parameters("x -> x") == ["x"]
    @test parameters("() -> 1") == []
end
