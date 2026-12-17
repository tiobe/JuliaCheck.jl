@testitem "Container helpers" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using .JuliaCheck.ContainerHelpers: container_with_contents

    "The kind of container that the expression of the code creates, or `nothing`."
    container(code::String) = container_with_contents(parsestmt(SyntaxNode, code))

    @testset "an array with elements" begin
        for code in ["[1, 2]", "[1]", "[\"a\", \"b\"]", "[x, y]", "[f(1), g(2)]", "[(1, 2), (3, 4)]",
                     "[[1], [2]]", "[0, xs...]", "[xs..., 0]", "[:a, :b]", "[1,\n2,\n3]"]
            @test container(code) == :array
        end
    end

    @testset "an array with the type of its elements" begin
        for code in ["Int[1, 2]", "UInt8[0x01]", "String[\"a\"]", "Float64[1.0, 2.0]", "Any[1, \"a\"]",
                     "Symbol[:a]", "Char['a']", "Bool[true]", "Vector{Int}[[1], [2]]",
                     "Tuple{Int, Int}[(1, 2)]", "Pair{String, Int}[\"a\" => 1]", "Int[0, xs...]"]
            @test container(code) == :array
        end
        # The types of Core and Base that are used as the type of an element.
        for code in ["Function[sin, cos]", "Type[Int, Float64]", "Tuple[(1, 2)]", "Module[Base, Core]",
                     "AbstractString[\"a\"]", "AbstractFloat[1.0]", "Signed[1]", "Unsigned[1]",
                     "Complex[1im]", "Rational[1//2]", "Cint[1, 2]", "Vector[[1], [2]]", "Dict[a, b]",
                     "Nothing[nothing]", "Pair[1 => 2]", "Complex{Float64}[1.0im]"]
            @test container(code) == :array
        end
        # Without elements, or with only a splat that can be empty.
        for code in ["Int[]", "String[]", "Vector{Int}[]", "Int[xs...]"]
            @test isnothing(container(code))
        end
        # The name of a variable before brackets is an index: the code does not say otherwise.
        for code in ["table[1]", "TABLE[1, 2]", "Rows[1]", "table[:a]", "Module.table[1]", "f(x)[1]"]
            @test isnothing(container(code))
        end
        # That includes a name that is written like a type, and a type that the program defines.
        for code in ["Workqueues[1]", "Point[Point(1, 2)]", "RegistrySpec[spec]", "Base.Int[1]"]
            @test isnothing(container(code))
        end
    end

    @testset "what is not an array that can be reported" begin
        for code in ["[]", "[xs...]", "[xs..., ys...]", "[1 2 3]", "[1 2; 3 4]", "[1; 2; 3]",
                     "[x for x in 1:3]", "(1, 2)", "()", "(a = 1, b = 2)", "zeros(3)", "collect(1:3)",
                     "copy(xs)", "Vector{Int}(undef, 3)", "Array{Int}(undef, 2, 2)", "1:3", "xs"]
            @test isnothing(container(code))
        end
    end

    @testset "a dictionary with entries" begin
        for code in ["Dict(\"a\" => 1)", "Dict(\"a\" => 1, \"b\" => 2)", "Dict{String, Int}(\"a\" => 1)",
                     "Base.Dict(\"a\" => 1)", "Dict(zip(keys, values))", "Dict(x => 1 for x in xs)",
                     "Dict([\"a\" => 1])", "Dict(; a = 1)", "Dict(pairs)", "IdDict{Symbol, Int}(:a => 1)",
                     "OrderedDict(\"a\" => 1)", "LittleDict(:a => 1)", "Dict{Int, Int}(a)"]
            @test container(code) == :dictionary
        end
        for code in ["Dict()", "Dict{String, Int}()", "Dict(;)", "Dict([])", "Dict(String[])",
                     "Dict(())", "IdDict()", "Dict{String, Int}(Pair{String, Int}[])"]
            @test isnothing(container(code))
        end
    end

    @testset "a chained assignment has the container of its last value" begin
        @test container("b = [1, 2]") == :array
        @test container("b = c = [1, 2]") == :array
        @test container("b = Dict(\"a\" => 1)") == :dictionary
        @test container("b = Set([1])") == :set
        @test container("b = Int[1]") == :array
        # Without a container with elements, whatever is assigned.
        for code in ["b = []", "b = c = Dict()", "b = zeros(3)", "b = Ref(0)", "b = 1", "b = (1, 2)"]
            @test isnothing(container(code))
        end
        # A broadcast and an operator update an array that is there, and create none.
        for code in ["b .= [1, 2]", "b += [1, 2]", "b .+= [1, 2]"]
            @test isnothing(container(code))
        end
    end

    @testset "a splat can be empty" begin
        # As in an array, `[xs...]`: the code does not show that there is anything to fill it.
        for code in ["Dict(; kw...)", "Dict(pairs...)", "Dict([pairs...])", "Dict(pairs..., more...)",
                     "Set(xs...)", "Set([xs...])", "Set((xs...,))", "Set(String[xs...])",
                     "Dict{String, Int}(; kw...)", "OrderedDict(pairs...)"]
            @test isnothing(container(code))
        end
        # Something that is not a splat next to it fills the container.
        @test container("Dict(\"a\" => 1, rest...)") == :dictionary
        @test container("Dict(; a = 1, kw...)") == :dictionary
        @test container("Dict(; kw..., a = 1)") == :dictionary
        @test container("Dict(pairs..., \"a\" => 1)") == :dictionary
        @test container("Set([1, xs...])") == :set
        @test container("Set(0, xs...)") == :set
    end

    @testset "a set with elements" begin
        for code in ["Set([1, 2])", "Set(xs)", "Set{Int}([1, 2])", "Set((1, 2))", "Base.Set([1])",
                     "Set(split(text))", "OrderedSet([1])", "IdSet{Int}([1])", "Set(Int[1])"]
            @test container(code) == :set
        end
        for code in ["Set()", "Set{Int}()", "Set([])", "Set(Int[])", "Set(())", "OrderedSet()"]
            @test isnothing(container(code))
        end
    end

    @testset "what is not a container that can be changed" begin
        # A Ref is how a value that functions change is held, and a lock holds no elements.
        for code in ["Ref(0)", "Ref{Int}(0)", "Base.RefValue{Int}(0)", "ReentrantLock()",
                     "Threads.Atomic{Int}(0)", "Channel{Int}(1)"]
            @test isnothing(container(code))
        end
        # A function that is not a constructor of a container, whatever it returns.
        for code in ["make_dict(\"a\" => 1)", "Dictionary(\"a\" => 1)", "dict(\"a\" => 1)", "f(Set([1]))"]
            @test isnothing(container(code))
        end
        # Types and literals.
        for code in ["Vector{Int}", "Union{Int, Nothing}", "1", "\"text\"", ":a", "nothing"]
            @test isnothing(container(code))
        end
    end
end
