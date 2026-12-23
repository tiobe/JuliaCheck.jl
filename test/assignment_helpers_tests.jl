@testitem "Assignment helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, parsestmt, children, kind, @K_str
    include("../src/Properties.jl")
    using .Properties: haschildren, is_assignment, is_keyword_argument, is_name_value_pair,
        is_named_union, is_parenthesized

    # Parse the whole input, as the checker does: the statements then have the file as parent.
    make_node(input::String)::SyntaxNode = parseall(SyntaxNode, input)
    "`node` and all the nodes below it."
    function with_descendants(node::SyntaxNode)::Vector{SyntaxNode}
        nodes = [node]
        if haschildren(node)
            for child in children(node)
                append!(nodes, with_descendants(child))
            end
        end
        return nodes
    end
    "The nodes of kind `=` in `code`, in source order."
    equals_nodes(code::String) = filter(n -> kind(n) == K"=", with_descendants(make_node(code)))

    @testset "is_assignment" begin
        for code in ["a = 1", "a, b = 1, 2", "a .= 1", "const a = 1", "global a = 1", "x = y = 2"]
            @test all(is_assignment, equals_nodes(code))
        end
        # A keyword argument, a default of a parameter and a field of a named tuple are not
        # assignments. The assignment that has them on the right side is one, and so is the
        # value of a keyword that is an assignment.
        for code in ["f(k = 1)", "f(; k = 1)", "f(a, k = 1; j = 2)", "f.(x, k = 1)",
                     "f.(x; k = 1)", "function f(; k = 1) end",
                     "function f(k::Int = 1) end", "f(k = 1) = 1", "(a = 1, b = 2)",
                     "(; a = 1)", "(a = 1,)"]
            @test !any(is_assignment, equals_nodes(code))
        end
        @test map(is_assignment, equals_nodes("a = f(k = 1)")) == [true, false]
        @test map(is_assignment, equals_nodes("a = (b = 1,)")) == [true, false]
        @test map(is_assignment, equals_nodes("f(k = (a = 1))")) == [false, true]
        @test map(is_assignment, equals_nodes("a = b = 1")) == [true, true]
        @test map(is_assignment, equals_nodes("x = (b = 1) + 2")) == [true, true]
        @test map(is_assignment, equals_nodes("f(k = 1, 3 * (a = 2))")) == [false, true]
        # The bare `=` token is a leaf, so it has no left and right side: it is not an assignment.
        # Treating it as one made the symbol table fail on `first(children(node))`.
        for code in [":(=)", "x = :(=)", "const x = :(=)"]
            token = last(equals_nodes(code))
            @test !haschildren(token)
            @test !is_assignment(token)
        end
    end

    @testset "is_keyword_argument" begin
        # For each `=` of the code, in source order: whether it is a keyword argument.
        keyword_flags(code::String) = map(is_keyword_argument, equals_nodes(code))

        # In a call, after a comma or after a semicolon, and in a broadcast.
        @test keyword_flags("f(k = 1)") == [true]
        @test keyword_flags("f(; k = 1)") == [true]
        @test keyword_flags("f(a, k = 1)") == [true]
        @test keyword_flags("f(a, k = 1, j = 2; i = 3)") == [true, true, true]
        @test keyword_flags("f.(x, k = 1)") == [true]
        @test keyword_flags("f.(x; k = 1)") == [true]
        @test keyword_flags("Foo{T}(k = 1)") == [true]
        @test keyword_flags("@m f(k = 1)") == [true]
        # The parameters of a signature are the same nodes, with or without a keyword.
        @test keyword_flags("function f(; k = 1) end") == [true]
        @test keyword_flags("function f(k = 1) end") == [true]
        @test keyword_flags("function f(k = 1) where T end") == [true]
        @test keyword_flags("f(k = 1) = 1") == [true]
        @test keyword_flags("f(; k = 1)::Int = 1") == [true]
        # With a type, the left side is a `::` and it is the same.
        @test keyword_flags("f(k::Int = 1)") == [true]
        @test keyword_flags("function f(; k::Int = 1) end") == [true]
        @test keyword_flags("f(p::Real = 1) = 1") == [true]
        @test keyword_flags("k::Int = 1") == [false]
        # Only a call written as `f(...)` has keyword arguments. The `=` is an operand of an
        # operator call, also inside a call or a broadcast, and it is the function that is
        # called in `(a = f)(2)`.
        @test keyword_flags("(a = 1) + 2") == [false]
        @test keyword_flags("x = (b = 1) + 2") == [false, false]
        @test keyword_flags("f((a = 1) + 2)") == [false]
        @test keyword_flags("f(k = 1, 3 * (a = 2))") == [true, false]
        @test keyword_flags("-(a = 1)") == [false]
        @test keyword_flags("!(a = 1)") == [false]
        @test keyword_flags("(a = 1)'") == [false]
        @test keyword_flags("a .+ (b = 1)") == [false]
        @test keyword_flags("(a = 1) |> g") == [false]
        @test keyword_flags("x in (a = 1)") == [false]
        @test keyword_flags("(a = f)(2)") == [false]
        @test keyword_flags("f(a = 1)(b = 2)") == [true, true]
        # The assignment that has a call as its value is not one, and the value of a keyword
        # can be an assignment.
        @test keyword_flags("a = f(k = 1)") == [false, true]
        @test keyword_flags("f(k = (a = 1))") == [true, false]
        @test keyword_flags("function f(; k = (a = 1)) end") == [true, false]
        # Not in a call: an assignment, a named tuple, a macro that is not a call, a `let`,
        # an indexing and a field with a default.
        @test keyword_flags("a = 1") == [false]
        @test keyword_flags("(a = 1, b = 2)") == [false, false]
        @test keyword_flags("(; a = 1)") == [false]
        @test keyword_flags("@m a = 1") == [false]
        @test keyword_flags("let a = 1 end") == [false]
        @test keyword_flags("x[i; k = 1]") == [false]
        @test keyword_flags("struct S\n    a::Int = 1\nend") == [false]
        # The bare `=` token is a leaf, without a left and a right side.
        @test keyword_flags(":(=)") == [false]
        # Known limitation: the parentheses are not in the tree, so a parenthesized
        # assignment that is an argument looks like a keyword argument.
        @test keyword_flags("f((k = 1))") == [true]
    end

    @testset "is_parenthesized" begin
        parenthesized_flags(code::String) = map(is_parenthesized, equals_nodes(code))
        # The parentheses are not in the syntax tree, so `f((a = 1))` looks like `f(a = 1)`.
        @test parenthesized_flags("f(a = 1)") == [false]
        @test parenthesized_flags("f((a = 1))") == [true]
        @test parenthesized_flags("f(b, (a = 1))") == [true]
        @test parenthesized_flags("f(( a = 1 ))") == [true]
        @test parenthesized_flags("f(((a = 1)))") == [true]
        # Only the node between the parentheses is parenthesized, not the one that holds it.
        @test parenthesized_flags("f(k = (a = 1))") == [false, true]
        @test parenthesized_flags("(a = 1) + 2") == [true]
        @test parenthesized_flags("x = (a = 1)") == [false, true]
        # A tuple has parentheses of its own, so its fields are not parenthesized.
        @test parenthesized_flags("(a = 1, b = 2)") == [false, false]
        @test parenthesized_flags("((a = 1), b = 2)") == [true, false]
        @test parenthesized_flags("(a = 1,)") == [false]
        @test parenthesized_flags("f((a = 1, b = 2))") == [false, false]
        @test parenthesized_flags("f(; a = 1)") == [false]
        @test parenthesized_flags("function f(a = 1) end") == [false]
        # A node without a parent is not parenthesized, also between parentheses.
        @test !is_parenthesized(parsestmt(SyntaxNode, "a = 1"))
        @test !is_parenthesized(parsestmt(SyntaxNode, "(a = 1)"))
    end

    @testset "is_name_value_pair" begin
        pair_flags(code::String) = map(is_name_value_pair, equals_nodes(code))
        # A keyword argument of a call, with or without a `;`, and with a type.
        @test pair_flags("f(k = 1)") == [true]
        @test pair_flags("f(a, k = 1, j = 2)") == [true, true]
        @test pair_flags("f(a; k = 1)") == [true]
        @test pair_flags("f(k::Int = 1)") == [true]
        @test pair_flags("Foo{T}(k = 1)") == [true]
        @test pair_flags("f(k = 1)(j = 2)") == [true, true]
        @test pair_flags("@m f(k = 1)") == [true]
        # The default value of a parameter: long form, short form and anonymous function.
        @test pair_flags("function f(a, k = 1; j = 2) end") == [true, true]
        @test pair_flags("f(k = 1) = 1") == [true]
        @test pair_flags("function (k = 1) end") == [true]
        @test pair_flags("(a, k = 1) -> a") == [true]
        # A field of a named tuple, and anything after a `;`.
        @test pair_flags("(a = 1, b = 2)") == [true, true]
        @test pair_flags("(a = 1,)") == [true]
        @test pair_flags("f((a = 1, b = 2))") == [true, true]
        @test pair_flags("(; a = 1)") == [true]
        # An assignment, also when it is the value of a keyword.
        @test pair_flags("a = 1") == [false]
        @test pair_flags("a = f(k = 1)") == [false, true]
        @test pair_flags("f(k = (a = 1))") == [true, false]
        @test pair_flags("let a = 1, b = 2 end") == [false, false]
        @test pair_flags("x[i; k = 1]") == [false]
        @test pair_flags("struct S\n    a::Int = 1\nend") == [false]
        @test pair_flags("x = 1, y = 2") == [false, false]
        # An assignment between parentheses has the syntax tree of a keyword argument.
        @test pair_flags("f((a = 1))") == [false]
        @test pair_flags("f(b, (a = 1))") == [false]
        @test pair_flags("((a = 1), b = 2)") == [false, true]
        # Operator calls, and the arguments of a macro call, are not looked at.
        @test pair_flags("(a = 1) + 2") == [false]
        @test pair_flags("-(a = 1)") == [false]
        @test pair_flags("@m(a = 1)") == [false]
        @test pair_flags("@m a = 1") == [false]
        # A broadcast call is left to the rule that checks the spaces: it does not check it.
        @test pair_flags("f.(k = 1)") == [false]
        @test pair_flags("f.(; k = 1)") == [true]
        # The bare `=` token is a leaf, without a left and a right side.
        @test pair_flags(":(=)") == [false]
    end

    @testset "is_named_union" begin
        for code in ["const A = Union{Int, Missing}", "const A{T} = Union{T, Nothing}",
                     "const A::Type = Union{Int, Missing}", "global const A = Union{Int, Missing}",
                     "const global A = Union{Int, Missing}"]
            @test is_named_union(first(equals_nodes(code)))
        end
        # `where` clauses wrap the union in one node each: they must not hide it.
        for code in ["const A = Union{T, Nothing} where T", "const A = Union{T, S} where {T, S}",
                     "const A = Union{T, S} where T where S", "const A{T} = Union{T, Nothing} where T",
                     "const A::Type = Union{T, Nothing} where T", "global const A = Union{T, Nothing} where T",
                     "const global A = Union{T, Nothing} where T"]
            @test is_named_union(first(equals_nodes(code)))
        end
        # Not a `const`, or the value is not a `Union{...}`.
        for code in ["A = Union{Int, Missing}", "global A = Union{Int, Missing}",
                     "const A = Vector{Int}", "const A = Union", "const A = 1",
                     "A = Union{T, Nothing} where T", "const A = Vector{T} where T",
                     "const A = Union where T"]
            @test !is_named_union(first(equals_nodes(code)))
        end
        # Known limitation: only a single name is recognized, not a tuple of names, whatever the value.
        for code in ["const A, B = Union{Int, Missing}, Union{Int, Nothing}",
                     "const A, B = Union{Int, Missing}", "const (A, B) = Union{Int, Missing}",
                     "const (A,) = Union{Int, Missing}", "global const A, B = Union{Int, Missing}"]
            @test !is_named_union(first(equals_nodes(code)))
        end
        # Malformed code that parses, but has no name on the left: `get_assignee` would throw on it.
        for code in ["const 1 = Union{Int, Missing}", "const \"s\" = Union{Int, Missing}",
                     "const ((),) = Union{Int, Missing}"]
            @test !is_named_union(first(equals_nodes(code)))
        end
        # The bare `=` token has no children to look at: it must be rejected, not fail.
        @test !is_named_union(last(equals_nodes("const A = :(=)")))
    end
end

@testitem "Variables that are mutated within a function" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using JuliaCheck: MutatingFunctionsHelpers

    mutated(code::String) = MutatingFunctionsHelpers.get_mutated_variables_in_scope(
        parsestmt(SyntaxNode, code))

    @test mutated("function f(a, b, c, d) push!(a, 1); b[1] = 1; c .= 1; d.x = 1 end") ==
        Set(["a", "b", "c", "d"])
    # In nested functions and blocks too.
    @test mutated("function f(a) if true g() = push!(a, 1) end end") == Set(["a"])
    # Quoted code does not run here.
    @test mutated("function f(a) quote push!(a, 1) end end") == Set{String}()
end

@testitem "The argument that lmul! and ldiv! overwrite" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using JuliaCheck: MutatingFunctionsHelpers

    mutated(call::String) = MutatingFunctionsHelpers.get_mutated_variables_in_scope(
        parsestmt(SyntaxNode, call))

    for (call, name) in [
            "lmul!(a, b)" => "b", "lmul!(2.0, b)" => "b", "lmul!(f(a), b)" => "b",
            "ldiv!(a, b)" => "b", "ldiv!(transpose(a), b)" => "b", "ldiv!(y, a, b)" => "y",
            "ldiv!(a, b; check=false)" => "b", "rmul!(a, b)" => "a", "rdiv!(a, b)" => "a",
            "mul!(y, a, b)" => "y"]
        @test mutated(call) == Set([name])
    end
    for call in ["lmul!(a, b.data)", "ldiv!(a, view(b, 1:2))", "rmul!(a.data, b)"]
        @test isempty(mutated(call))
    end
end

@testitem "Mutating calls with a module, and methods of lmul! and ldiv!" begin
    using JuliaSyntax: SyntaxNode, parsestmt, SourceFile
    using JuliaCheck: MutatingFunctionsHelpers, Analysis

    mutated(call::String) = MutatingFunctionsHelpers.get_mutated_variables_in_scope(
        parsestmt(SyntaxNode, call))

    for (call, name) in ["Base.push!(a, 1)" => "a", "A.B.push!(a, 1)" => "a",
            "LinearAlgebra.lmul!(a, b)" => "b", "Base.:push!(a, 1)" => "a"]
        @test mutated(call) == Set([name])
    end
    for call in ["Base.:!(a)", "Base.:!=(a, b)", "Base.length(a)", "!a",
            "BLAS.gemv!(a, b, c)", "LinearAlgebra.LAPACK.trtrs!(a, b)"]
        @test isempty(mutated(call))
    end

    function reports(code)
        check = Analysis.FunctionsMutateOnlyZeroOrOneArguments.Check()
        source = SourceFile(code; filename="test_file.jl")
        return length(Analysis.run_analysis(source, Analysis.AbstractCheck[check]))
    end
    for name in ["lmul!", "ldiv!", "LinearAlgebra.ldiv!"]
        @test reports("function $name(a, b)\n    b .= 0\nend") == 0
        @test reports("$name(a, b::T; c=1) where {T} = fill!(b, 0)") == 0
    end
    for code in ["ldiv!(y, a, b) = fill!(a, 0)", "rmul!(a, b) = fill!(b, 0)",
            "f!(a, b) = fill!(b, 0)", "lmul!(a, b; c) = fill!(c, 0)"]
        @test reports(code) == 1
    end
end

@testitem "Resizing calls that name their module" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    function reports(code)
        check = Analysis.AvoidResizingArraysAndVectorsAfterInitialization.Check()
        source = SourceFile(code; filename="test_file.jl")
        return length(Analysis.run_analysis(source, Analysis.AbstractCheck[check]))
    end

    for code in ["push!(v, 1)", "Base.push!(v, 1)", "Base.:push!(v, 1)", "A.B.empty!(v)"]
        @test reports(code) == 1
    end
    for code in ["Base.sort!(v)", "Base.:!(v)", "Base.length(v)", "push!.(v, 1)"]
        @test reports(code) == 0
    end
end

@testitem "Resizing calls on any argument, but not method definitions" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    function reports(code)
        check = Analysis.AvoidResizingArraysAndVectorsAfterInitialization.Check()
        source = SourceFile(code; filename="test_file.jl")
        return length(Analysis.run_analysis(source, Analysis.AbstractCheck[check]))
    end

    for code in ["push!(s.items, 1)", "push!(d[k], 1)", "resize!(nonzeros(a), 2)",
            "push!(s.items::Vector{Int}, 1)", "append!([1], v)", "pop!(() -> 1, s, k)",
            "f(x) = push!(x.items, 1)", "x = push!(s.v, 1)::Vector",
            "function f(s)\n    push!(s.v, 1)\nend"]
        @test reports(code) == 1
    end
    for code in ["push!()", "function Base.push!(s::Stack, x)\nend", "push!(s::Stack, x) = s",
            "Base.push!(s::S{T}, x)::S{T} where {T} = s", "push!(A, a, b) = A",
            "function pop!(s)::Int where {T}\nend", "function empty! end"]
        @test reports(code) == 0
    end
end
