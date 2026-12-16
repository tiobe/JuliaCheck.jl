using TestItems: @testitem

@testitem "Calls of enumerate" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using .JuliaCheck.IterationHelpers: is_enumerate_call

    enumerate_call(code::String) = is_enumerate_call(parsestmt(SyntaxNode, code))

    @testset "the function of Julia, with one argument" begin
        @test enumerate_call("enumerate(names)")
        @test enumerate_call("enumerate(zip(names, values))")
        @test enumerate_call("enumerate([1, 2, 3])")
        @test enumerate_call("Base.enumerate(names)")
        @test enumerate_call("Iterators.enumerate(names)")
        @test enumerate_call("Base.Iterators.enumerate(names)")
    end

    @testset "anything else" begin
        @test !enumerate_call("my_enumerate(names)")
        @test !enumerate_call("Other.enumerate(names)")
        @test !enumerate_call("enumerate")
        @test !enumerate_call("enumerate()")
        @test !enumerate_call("enumerate(names, values)")
        @test !enumerate_call("enumerate(names...)")
        @test !enumerate_call("names |> enumerate")
        @test !enumerate_call("zip(enumerate(names), values)")
        @test !enumerate_call("collect(names)")
        @test !enumerate_call("-names")
    end
end

@testitem "Patterns of two parts" begin
    using JuliaSyntax: SyntaxNode, parsestmt, sourcetext
    using .JuliaCheck.IterationHelpers: pair_pattern

    # The text of the index and of the element, or `nothing` if it is not a pair.
    function parts(code::String)
        result = pair_pattern(parsestmt(SyntaxNode, code))
        return isnothing(result) ? nothing : collect(strip.(sourcetext.(result)))
    end

    @test parts("(i, x)") == ["i", "x"]
    @test parts("(_, x)") == ["_", "x"]
    @test parts("(i, (a, b))") == ["i", "(a, b)"]
    @test parts("(i, x::Int)") == ["i", "x::Int"]

    @test isnothing(parts("pair"))
    @test isnothing(parts("(i,)"))
    @test isnothing(parts("(i, x, y)"))
    @test isnothing(parts("()"))
    @test isnothing(parts("(i, rest...)"))
    @test isnothing(parts("(items..., x)"))
    @test isnothing(parts("[i, x]"))
    @test isnothing(parts("f(i, x)"))
end

@testitem "Names that a pattern binds" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using .JuliaCheck.IterationHelpers: binding_names

    names(code::String) = binding_names(parsestmt(SyntaxNode, code))

    @test names("x") == [:x]
    @test names("(i, x)") == [:i, :x]
    @test names("(i, (a, b))") == [:i, :a, :b]
    @test names("((i, j), x)") == [:i, :j, :x]

    # The type of a name is not a name, and neither is `_`, which cannot be read.
    @test names("x::Int") == [:x]
    @test names("(i, x::Vector{Int})") == [:i, :x]
    @test names("::Int") == Symbol[]
    @test names("_") == Symbol[]
    @test names("(_, x)") == [:x]
    @test names("(_, _)") == Symbol[]
    @test names("()") == Symbol[]
    @test names("1") == Symbol[]
end

@testitem "Use of a name" begin
    using JuliaSyntax: SyntaxNode, parsestmt, children
    using .JuliaCheck.IterationHelpers: is_name_used

    # Whether `name` is used in `code`, which comes after the pattern `(i, x)`: the pattern
    # is the part that is not searched.
    function used(name::Symbol, code::String)
        node = parsestmt(SyntaxNode, "(i, x); " * code)
        return is_name_used(name, node, first(children(node)))
    end

    @testset "a name that is used" begin
        @test used(:i, "println(i)")
        @test used(:x, "x + 1")
        @test used(:i, "[i for _ in 1:3]")
        @test used(:i, "\"index: \$i\"")
        @test used(:i, "\"index: \$(i + 1)\"")
        @test used(:i, "f(j -> j + i)")
        @test used(:i, "@show i")
        @test used(:i, "lookup[i]")
    end

    @testset "a name that is not used" begin
        @test !used(:i, "println(x)")
        @test !used(:x, "println(i)")
        @test !used(:i, "println(index)")
        @test !used(:i, "println(\"i\")")
        @test !used(:i, "i_next = 1")
        @test !used(:i, "nothing")
        @test !used(:x, "nothing")
    end

    @testset "a name that may be used, which is not told apart" begin
        # The search is for the name, so a use that it cannot tell from the pattern's
        # counts: the answer is never wrongly `false`.
        @test used(:i, "point.i")
        @test used(:i, "f(; i = 1)")
        @test used(:i, ":i")
        @test used(:i, "i = 2")
    end

    @testset "the part that is left out is not searched" begin
        node = parsestmt(SyntaxNode, "(i, x); (i, x)")
        first_tuple, second_tuple = children(node)
        @test is_name_used(:i, node, first_tuple)
        @test is_name_used(:i, node, second_tuple)
        @test !is_name_used(:i, first_tuple, first_tuple)
    end
end
