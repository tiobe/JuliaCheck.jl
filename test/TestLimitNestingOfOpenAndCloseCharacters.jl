#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files. That makes it easy to check exact positions, byte ranges and levels.
=#
@testitem "LimitNestingOfOpenAndCloseCharacters.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.LimitNestingOfOpenAndCloseCharacters: Check, MAX_NESTING

    function violations(text; options...)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check(; options...)])
    end
    positions(text) = [v.linepos for v in violations(text)]
    "The text each violation of `text` covers, sliced from the bytes of the source."
    function covered(text)
        return [String(codeunits(v.sourcefile.code)[v.bufferrange])
                for v in violations(text)]
    end
    "The deepest level that the message of each violation of `text` gives."
    levels(text) = [parse(Int, match(r"nests (\d+) pairs", v.msg)[1]) for v in violations(text)]

    @testset "the limit is three pairs" begin
        @test MAX_NESTING == 3
    end

    @testset "the option max_nesting" begin
        @test Check().max_nesting == MAX_NESTING
        @test Analysis.options(Check) == (max_nesting=Int,)
        deep = "f(g(h(i(1))))\n"
        # The limit is the deepest level that is fine, and the message gives it.
        @test isempty(violations(deep; max_nesting=4))
        @test length(violations(deep; max_nesting=3)) == 1
        @test length(violations(deep; max_nesting=2)) == 1
        message(limit) = "This expression nests 4 pairs of brackets and quotation marks, " *
            "but the limit is $limit."
        @test only(violations(deep; max_nesting=2)).msg == message(2)
        @test only(violations(deep; max_nesting=1)).msg == message(1)
        # The first character that opens a pair that is too deep moves with the limit.
        @test [v.linepos for v in violations(deep; max_nesting=1)] == [(1, 4)]
        @test [v.linepos for v in violations(deep; max_nesting=2)] == [(1, 6)]
        @test [v.linepos for v in violations(deep; max_nesting=3)] == [(1, 8)]
        @test_throws ArgumentError Check(max_nesting=0)
    end

    @testset "up to three pairs are fine, the fourth is reported" begin
        @test isempty(violations(""))
        @test isempty(violations("x = 1\n"))
        @test isempty(violations("f(1)\n"))
        @test isempty(violations("f(g(1))\n"))
        @test isempty(violations("f(g(h(1)))\n"))
        @test positions("f(g(h(i(1))))\n") == [(1, 8)]
        @test covered("f(g(h(i(1))))\n") == ["("]
        @test levels("f(g(h(i(1))))\n") == [4]
    end

    @testset "each kind of bracket counts" begin
        @test isempty(violations("f([{1}])\n"))
        @test covered("f([{(1)}])\n") == ["("]
        @test covered("[[[[1]]]]\n") == ["["]
        @test covered("x = (((((1)))))\n") == ["("]
        @test covered("a[b[c[d[1]]]]\n") == ["["]
        @test covered("Dict{String, Vector{Tuple{Int, Vector{Int}}}}()\n") == ["{"]
        @test covered("(a, (b, (c, (d, e))))\n") == ["("]
        @test covered("f(a, [b, (c, {d})])\n") == ["{"]
    end

    @testset "the ticket's example" begin
        bad = "println(join(sort([abs(rand(Int64)) % 10 for i::Int64 in range(1, 5)]), \", \"))\n"
        @test positions(bad) == [(1, 19)]
        @test covered(bad) == ["["]
        @test levels(bad) == [6]

        good = """
        values = map(rand(Int, 5)) do n
            abs(n) % 10
        end

        sort!(values)
        join(values, ", ") |> println
        """
        @test isempty(violations(good))
    end

    @testset "the range is the character that opens the pair" begin
        text = "ωω = f(g(h(i(1))))\n"
        # `ω` takes two bytes, so the fourth opening parenthesis is at byte 15, column 13.
        @test [v.bufferrange for v in violations(text)] == [15:15]
        @test positions(text) == [(1, 13)]
        @test positions("x = 1\ny = f(g(h(i(1))))\n") == [(2, 12)]
    end

    @testset "one violation for each expression" begin
        # Three pairs too deep inside the same one.
        @test length(violations("f(g(h(a[1], b[2], c[3])))\n")) == 1
        @test covered("f(g(h(a[1], b[2], c[3])))\n") == ["["]
        # The level that the violation gives is the deepest one.
        @test levels("f(g(h([[[1]]])))\n") == [6]
        @test levels("f(g(h(a[1], [[[2]]])))\n") == [6]
        # Several statements, and several expressions in a statement, are reported each.
        @test length(violations("f(g(h(i(1))))\nf(g(h(i(2))))\n")) == 2
        @test positions("f(g(h(i(1))))\nf(g(h(i(2))))\n") == [(1, 8), (2, 8)]
        @test length(violations("x = f(g(h(i(1)))) + f(g(h(i(2))))\n")) == 2
        # The violations are in the order of the source.
        @test positions("f(g(h(i(1)))) + a(b(c(d(2))))\n") == [(1, 8), (1, 24)]
    end

    @testset "quotation marks are pairs" begin
        @test isempty(violations("\"text\"\n"))
        @test isempty(violations("f(g(\"text\"))\n"))
        @test covered("f(g(h(\"text\")))\n") == ["\""]
        @test positions("f(g(h(\"text\")))\n") == [(1, 7)]
        @test levels("f(g(h(\"text\")))\n") == [4]
        @test covered("f(g(h(\"\"\"text\"\"\")))\n") == ["\"\"\""]
        @test covered("f(g(h(\"\"\"\nmany\nlines\n\"\"\")))\n") == ["\"\"\""]
        # Adjacent strings are siblings.
        @test isempty(violations("f(\"a\", \"b\", \"c\", \"d\")\n"))
        @test isempty(violations("\"a\" * \"b\" * \"c\" * \"d\" * \"e\"\n"))
    end

    @testset "the parentheses of an interpolation are pairs, like the quotes around them" begin
        # `println(`, the quotes, `$(` and `sum(`.
        @test positions("println(\"Total: \$(sum(xs))\")\n") == [(1, 22)]
        @test levels("println(\"Total: \$(sum(xs))\")\n") == [4]
        @test isempty(violations("println(\"Total: \$(total)\")\n"))
        @test isempty(violations("println(\"Total: \$total\")\n"))
        @test isempty(violations("\"Total: \$(sum(xs))\"\n"))
        @test levels("\"a \$(f(g(h(\"b \$(i(1))\"))))\"\n") == [8]
        # A multiline string and a docstring.
        @test length(violations("x = f(\"\"\"\n\$(g(h(1)))\n\"\"\")\n")) == 1
        @test isempty(violations("\"\"\"\nA docstring with (parentheses).\n\"\"\"\nf() = 1\n"))
    end

    @testset "text is not code" begin
        # The quotes count, what is between them does not.
        @test isempty(violations("f(g(\"((((((((\"))\n"))
        @test covered("f(g(h(\"((((((((\")))\n") == ["\""]
        @test isempty(violations("f(g(h('(')))\n"))
        @test isempty(violations("x = '('; y = ')'\n"))
        @test isempty(violations("f(g(h(`ls ((((`)))\n"))
        @test isempty(violations("x = raw\"((((((\"\n"))
        @test isempty(violations("x = r\"((((((\"\n"))
        @test isempty(violations("f(g(raw\"((((((\"))\n"))
        @test isempty(violations("x = var\"a(((((\"\n"))
        @test isempty(violations("# f(g(h(i(1))))\n"))
        @test isempty(violations("x = 1  #= f(g(h(i(1)))) =#\n"))
        @test isempty(violations("f(g(h(1)))  # a(b(c(d(1))))\n"))
    end

    @testset "pairs that follow each other are not nested" begin
        @test isempty(violations("a[1][2][3][4][5]\n"))
        @test isempty(violations("f(a)(b)(c)(d)(e)\n"))
        @test isempty(violations("f(a)(g(b))(h(c))\n"))
        @test isempty(violations("f(a, b, c, d, e, g(h(1)), [1, 2, 3], (4, 5))\n"))
        @test isempty(violations("x = (a + b) * (c + d) * (e + f) * (g + h)\n"))
        @test isempty(violations("f(1)\ng(2)\nh(3)\n"))
        @test isempty(violations("a.b.c.d.e.f(1)\n"))
    end

    @testset "the parentheses that JuliaSyntax drops are counted" begin
        @test covered("x = (((((1)))))\n") == ["("]
        @test covered("f((((a + b))))\n") == ["("]
        @test covered("f(g(((a + b)) * 2))\n") == ["("]
        @test isempty(violations("x = (((1)))\n"))
        @test isempty(violations("x = ((a + b) * (c + d)) / ((e + f) * (g + h))\n"))
    end

    @testset "the body of a block starts counting again" begin
        # The body of the function is inside parentheses, but its statements are expressions
        # of their own.
        text = """
        f(g(h(x -> begin
            i(j(k(1)))
            m(1)
        end)))
        """
        @test isempty(violations(text))
        # Too deep inside the body: reported there, once.
        text = """
        f(g(h(x -> begin
            i(j(k(l(1))))
        end)))
        """
        @test positions(text) == [(2, 12)]
        @test levels(text) == [4]
        # And the line that starts the block counts on its own.
        text = """
        f(g(h(i(x -> begin
            j(1)
        end))))
        """
        @test positions(text) == [(1, 8)]
        # Function bodies, `if`, `for`, `do` and `let`.
        text = """
        function f(x)
            g(h(i(1)))
            if a(b(c(d(1))))
                g(h(i(1)))
            end
        end
        """
        @test positions(text) == [(3, 15)]
        @test isempty(violations("map(xs) do x\n    f(g(h(x)))\nend\n"))
        @test positions("map(f(g(h(xs)))) do x\n    x\nend\n") == [(1, 10)]
        @test isempty(violations("for x in f(g(h(xs)))\n    f(g(h(x)))\nend\n"))
        @test isempty(violations("let a = f(g(h(1)))\n    f(g(h(a)))\nend\n"))
        @test isempty(violations("module M\nf(g(h(1)))\nend\n"))
        @test isempty(violations("struct S\n    a::Vector{Vector{Int}}\nend\n"))
    end

    @testset "a block in parentheses is a pair" begin
        @test covered("f(g(h((a; b))))\n") == ["("]
        @test isempty(violations("f(g((a; b)))\n"))
    end

    @testset "a signature counts too" begin
        text = "function f(x::Dict{String, Vector{Tuple{Int, Int}}})\nend\n"
        @test positions(text) == [(1, 40)]
        @test covered(text) == ["{"]
        @test isempty(violations("function f(x::Dict{String, Vector{Int}})\nend\n"))
        @test isempty(violations("f(x::Vector{T}) where {T} = x\n"))
        @test isempty(violations("const Table = Dict{String, Vector{Tuple{Int, Int}}}\n"))
        @test covered("const Table = Dict{String, Vector{Tuple{Int, Vector{Int}}}}\n") == ["{"]
    end

    @testset "macros, comprehensions and keyword arguments" begin
        @test covered("@m(f(g(h(1))))\n") == ["("]
        @test isempty(violations("@m f(g(h(1)))\n"))
        @test covered("[f(g(h(x))) for x in xs]\n") == ["("]
        @test covered("[x for x in f(g(h(xs)))]\n") == ["("]
        @test covered("f(g(h(a = i(1))))\n") == ["("]
        @test covered("f(a; k = g(h(i(1))))\n") == ["("]
        @test covered("x = T[f(g(h(1)))]\n") == ["("]
        @test covered("x = a.b(c(d(e(1))))\n") == ["("]
        @test covered("x = f.(g.(h.(i.(1))))\n") == ["("]
        @test covered("f(g(h(x -> i(x))))\n") == ["("]
    end
end
