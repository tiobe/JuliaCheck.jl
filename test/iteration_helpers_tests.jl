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

@testitem "Mentions of a name" begin
    using JuliaSyntax: SyntaxNode, parsestmt, children, first_byte
    using .JuliaCheck.IterationHelpers: name_mentions

    mentions(name::Symbol, code::String) = name_mentions(name, parsestmt(SyntaxNode, code))

    @test length(mentions(:i, "f(i, j, i)")) == 2
    @test isempty(mentions(:i, "f(index, j)"))
    @test isempty(mentions(:i, "\"i\""))
    @test length(mentions(:i, "\"index: \$i\"")) == 1
    @test length(mentions(:i, "i")) == 1

    @testset "in the order of the source" begin
        positions = first_byte.(mentions(:i, "[i, [i], f(i)]"))
        @test issorted(positions)
        @test length(positions) == 3
    end

    @testset "the part that is left out is not searched" begin
        node = parsestmt(SyntaxNode, "(i; i += 1; f(i))")
        statement = children(node)[2]
        @test length(name_mentions(:i, node)) == 3
        @test length(name_mentions(:i, node, statement)) == 2
    end
end

@testitem "Reads of a variable" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using .JuliaCheck.IterationHelpers: is_variable_read, name_mentions

    # Whether each mention of `name` in the code reads a variable.
    function reads(name::Symbol, code::String)
        return is_variable_read.(name_mentions(name, parsestmt(SyntaxNode, code)))
    end

    @testset "a read" begin
        @test reads(:i, "i") == [true]
        @test reads(:i, "f(i)") == [true]
        @test reads(:i, "g(i, i)") == [true, true]
        @test reads(:i, "\"index: \$i\"") == [true]
        @test reads(:i, "values[i]") == [true]
        @test reads(:i, "values[i] = 1") == [true]
        @test reads(:i, "f(; i)") == [true]
        @test reads(:i, "i + 1") == [true]
        @test reads(:i, "j = i") == [true]
        @test reads(:i, "j = (i, 1)") == [true]
        @test reads(:i, "for x in i end") == [true]
    end

    @testset "not a read" begin
        @test reads(:i, "i = 1") == [false]
        @test reads(:i, "i += 1") == [false]
        @test reads(:i, "i::Int = 1") == [false]
        @test reads(:i, "(i, j) = values") == [false]
        @test reads(:i, "(j, (i, k)) = values") == [false]
        @test reads(:i, "for i in values end") == [false]
        @test reads(:i, "for (i, x) in values end") == [false]
        @test reads(:i, "f(i = 1)") == [false]
        @test reads(:i, "f(; i = 1)") == [false]
        @test reads(:i, "point.i") == [false]
        @test reads(:i, ":i") == [false]
        @test reads(:i, "i = i + 1") == [false, true]
        @test reads(:i, "point.i + i") == [false, true]
    end
end

@testitem "Assignments to a name" begin
    using JuliaSyntax: SyntaxNode, parsestmt, children
    using .JuliaCheck.IterationHelpers: assigns_name
    using .JuliaCheck.SyntaxNodeHelpers: find_descendants

    assigns(name::Symbol, code::String) = assigns_name(parsestmt(SyntaxNode, code), name)

    @testset "an assignment to the name" begin
        @test assigns(:i, "i = 1")
        @test assigns(:i, "i += 1")
        @test assigns(:i, "i -= 1")
        @test assigns(:i, "i .+= 1")
        @test assigns(:i, "i = i + 1")
        @test assigns(:i, "i::Int = 1")
        @test assigns(:i, "(i, j) = f()")
        @test assigns(:i, "(j, i) = f()")
        @test assigns(:i, "(j, (k, i)) = f()")
        # A keyword argument is parsed as an assignment, so it is one here.
        @test assigns_name(children(parsestmt(SyntaxNode, "f(i = 1)"))[2], :i)
    end

    @testset "the variable of an iteration" begin
        # The `in` of `for i in xs`, that is the first part of the iteration of the loop.
        spec_of(code) = first(children(first(children(parsestmt(SyntaxNode, code)))))
        @test assigns_name(spec_of("for i in xs end"), :i)
        @test !assigns_name(spec_of("for i in xs end"), :xs)
        @test assigns_name(spec_of("for (i, x) in xs end"), :x)
        @test !assigns_name(spec_of("for (i, x) in xs end"), :xs)
    end

    @testset "not an assignment to the name" begin
        @test !assigns(:i, "j = 1")
        @test !assigns(:i, "j = i")
        @test !assigns(:i, "values[i] = 1")
        @test !assigns(:i, "point.i = 1")
        @test !assigns(:i, "f(i)")
        @test !assigns(:i, "i")
        @test !assigns(:i, "i == 1")
        @test !assigns(:i, "(j, k) = f()")
    end

    @testset "a node that has no parts, like the token `=` in `:(=)`" begin
        node = parsestmt(SyntaxNode, ":(=)")
        nodes = find_descendants(n -> true, node)
        @test !isempty(nodes)
        @test !any(n -> assigns_name(n, :i), nodes)
    end
end

@testitem "Increases by one" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using .JuliaCheck.IterationHelpers: incremented_name

    incremented(code::String) = incremented_name(parsestmt(SyntaxNode, code))

    @test incremented("i += 1") == :i
    @test incremented("i = i + 1") == :i
    @test incremented("i = 1 + i") == :i
    @test incremented("counter_2 += 1") == :counter_2

    @test isnothing(incremented("i += 2"))
    @test isnothing(incremented("i += 1_0"))
    @test isnothing(incremented("i += 1.0"))
    @test isnothing(incremented("i += 0x01"))
    @test isnothing(incremented("i -= 1"))
    @test isnothing(incremented("i *= 1"))
    @test isnothing(incremented("i .+= 1"))
    @test isnothing(incremented("i = i + 2"))
    @test isnothing(incremented("i = j + 1"))
    @test isnothing(incremented("i = i - 1"))
    @test isnothing(incremented("i = i + j"))
    @test isnothing(incremented("i = f(i, 1)"))
    @test isnothing(incremented("i = 1"))
    @test isnothing(incremented("values[i] += 1"))
    @test isnothing(incremented("point.i += 1"))
    @test isnothing(incremented("i"))
    @test isnothing(incremented("f(i)"))
end

@testitem "Assignments of an integer" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using .JuliaCheck.IterationHelpers: integer_assignment

    integer(code::String) = integer_assignment(parsestmt(SyntaxNode, code))

    @test integer("i = 0") == (:i, 0)
    @test integer("i = 1") == (:i, 1)
    @test integer("counter = 42") == (:counter, 42)
    @test integer("i = 1_000") == (:i, 1000)

    # A sign next to the number is part of the literal. With a space, or with parentheses,
    # it is a call.
    @test integer("i = -1") == (:i, -1)
    @test integer("i = -1_000") == (:i, -1000)
    @test integer("i = +1") == (:i, 1)
    @test isnothing(integer("i = - 1"))
    @test isnothing(integer("i = -(1)"))
    @test isnothing(integer("i = -j"))

    @test isnothing(integer("i = 0x01"))
    @test isnothing(integer("i = 1.0"))
    @test isnothing(integer("i = length(values)"))
    @test isnothing(integer("i = j"))
    @test isnothing(integer("i::Int = 0"))
    @test isnothing(integer("(i, j) = (0, 1)"))
    @test isnothing(integer("values[i] = 0"))
    @test isnothing(integer("i += 1"))
    @test isnothing(integer("i"))
    @test isnothing(integer("0"))
end

@testitem "Loop variables of a comprehension" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using .JuliaCheck.IterationHelpers: loop_variables

    variables(code::String) = loop_variables(parsestmt(SyntaxNode, code))

    @testset "one iteration" begin
        @test variables("[x for x in xs]") == [:x]
        @test variables("[x for x = xs]") == [:x]
        @test variables("[x for x ∈ xs]") == [:x]
        @test variables("Float64[x for x in xs]") == [:x]
        @test variables("[(i, x) for (i, x) in enumerate(xs)]") == [:i, :x]
        @test variables("[w for (w, p, d) in zip(ws, ps, ds)]") == [:w, :p, :d]
    end

    @testset "many iterations, in the order of the source" begin
        @test variables("[i for i in a, j in b, k in c]") == [:i, :j, :k]
        @test variables("[i for i in a for j in b for k in c]") == [:i, :j, :k]
        @test variables("[i for i in a, j in b for k in c]") == [:i, :j, :k]
        @test variables("[i for i in a for (j, k) in b]") == [:i, :j, :k]
    end

    @testset "a filter does not hide the iterations around it" begin
        @test variables("[i for i in a if i > 0]") == [:i]
        @test variables("[i for i in a for j in b if i < j]") == [:i, :j]
        @test variables("[i for i in a if i > 0 for j in b]") == [:i, :j]
    end

    @testset "patterns" begin
        @test variables("[a for (a, (b, c)) in xs]") == [:a, :b, :c]
        @test variables("[a for (a, rest...) in xs]") == [:a, :rest]
        @test variables("[a for (a::Int, b::Float64) in xs]") == [:a, :b]
        @test variables("[a for (a, _, _) in xs]") == [:a]
        @test variables("[0 for _ in a, _ in b]") == Symbol[]
        @test variables("[a for (; a, b) in xs]") == [:a, :b]
        @test variables("[a for (a, (b, c)::Tuple) in xs]") == [:a, :b, :c]
        @test variables("[a for a::Int in xs]") == [:a]
    end

    @testset "a target that is assigned to is read, and binds nothing" begin
        @test variables("[a for (a, b[i]) in xs]") == [:a]
        @test variables("[a for (a, b[i], c) in xs]") == [:a, :c]
        @test variables("[a for (a, b.c) in xs]") == [:a]
        @test variables("[a for (a, b.c.d, e[1][2]) in xs]") == [:a]
        @test variables("[a for b[i] in xs]") == Symbol[]
        @test variables("[a for b.c in xs]") == Symbol[]
    end

    @testset "a name is counted once" begin
        @test variables("[x for x in a for x in b]") == [:x]
    end

    @testset "the variables of another comprehension inside are not counted" begin
        @test variables("[[i for i in a, j in b] for k in c]") == [:k]
        @test variables("[i for i in [j for j in b]]") == [:i]
    end

    @testset "a generator that has no brackets" begin
        @test variables("(a for (a, b, c) in xs)") == [:a, :b, :c]
        @test variables("sum(a for a in xs)") == Symbol[]  # a call, not a generator
    end

    @testset "anything else has no loop variables" begin
        @test variables("for a in xs end") == Symbol[]
        @test variables("[1, 2, 3]") == Symbol[]
        @test variables("a") == Symbol[]
    end
end

@testitem "The end of a range that counts from 1" begin
    using JuliaSyntax: SyntaxNode, parsestmt, sourcetext
    using JuliaCheck: IterationHelpers
    using .IterationHelpers: one_based_range_end

    "The text of the end of the range in `code`, or `nothing`."
    function end_of(code::String)::Union{String, Nothing}
        node = one_based_range_end(parsestmt(SyntaxNode, code))
        return isnothing(node) ? nothing : String(sourcetext(node))
    end

    for code in (
        "1:length(a)", "range(1, length(a))", "range(1; stop=length(a))",
        "range(1, stop=length(a))", "range(start=1, stop=length(a))",
        "range(1; length=length(a))",
    )
        @test end_of(code) == "length(a)"
    end
    @test end_of("1:n") == "n"

    for code in (
        "2:length(a)", "0:length(a)", "firstindex(a):length(a)", "1:2:length(a)",
        "(1:2):length(a)", "range(2, length(a))", "range(1, length(a); step=2)",
        "range(1, length(a), 3)", "range(1; stop=length(a), length=3)",
        "range(1; step=2, length=length(a))", "range(; stop=length(a))", "length(a)",
        "a - b",
    )
        @test isnothing(end_of(code))
    end
end

@testitem "The iteration specifications of a for loop" begin
    using JuliaSyntax: SyntaxNode, parsestmt, sourcetext
    using JuliaCheck: IterationHelpers
    using .IterationHelpers: iteration_specifications

    function specifications(code::String)::Vector{Tuple{String, String}}
        specs = iteration_specifications(parsestmt(SyntaxNode, code))
        return [(String(strip(sourcetext(v))), String(strip(sourcetext(e)))) for (v, e) in specs]
    end

    @test specifications("for i in 1:3 end") == [("i", "1:3")]
    @test specifications("for i in 1:3, (j, k) = pairs end") ==
        [("i", "1:3"), ("(j, k)", "pairs")]
    @test isempty(specifications("while true end"))
end

@testitem "Iteration parts" begin
    using JuliaSyntax: SyntaxNode, parsestmt, sourcetext
    include("../src/Properties.jl"); using .Properties: get_iteration_parts

    make_node(input::String)::SyntaxNode = parsestmt(SyntaxNode, input)

    variable, collection = get_iteration_parts(make_node("for i in eachindex(v) end"))
    @test strip(sourcetext(variable)) == "i"
    @test strip(sourcetext(collection)) == "eachindex(v)"

    # A node that is not a `for` loop has no parts.
    for code in ["while true end", "f(x)", "[i for i in v]", "x"]
        @test get_iteration_parts(make_node(code)) == (nothing, nothing)
    end
end
