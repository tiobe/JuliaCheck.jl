@testitem "Operator helpers" begin
    using JuliaSyntax: SyntaxNode, parsestmt, parseall, children, kind, numchildren, sourcetext,
        @K_str
    include("../src/Properties.jl"); using .Properties: infix_operator_name,
        is_boolean_operator, is_eq_neq_comparison,
        is_equality_comparison, is_function_call
    include("../src/SyntaxNodeHelpers.jl"); using .SyntaxNodeHelpers: calls_function,
        chained_operators, infix_operands, is_chain_head, leftmost_operand

    make_node(input::String)::SyntaxNode = parsestmt(SyntaxNode, input)
    is_pipe(node::SyntaxNode)::Bool = infix_operator_name(node) == "|>"
    # The source text of a nested operand can start with the whitespace before it.
    texts(nodes) = map(strip ∘ sourcetext, nodes)

    @testset "infix_operator_name" begin
        # The name is the same with and without broadcasting.
        for (code, name) in ["a + b" => "+", "a .+ b" => "+", "a |> f" => "|>",
                             "a .|> f" => "|>", "a == b" => "==", "a .== b" => "==",
                             "a < b" => "<"]
            @test infix_operator_name(make_node(code)) == name
        end
        # The kind tells the two apart.
        @test kind(make_node("a + b")) == K"call"
        @test kind(make_node("a .+ b")) == K"dotcall"
        # Only an infix operator call has a name, in particular not a call that has an
        # operator as an argument.
        for code in ["a", "f(a, b)", "f(==, NaN)", "(==)(a, b)", "f.(a, b)", "-a", "a'",
                     "a + b + c", "a == b == c", "a || b", "a = b"]
            @test isnothing(infix_operator_name(make_node(code)))
        end
    end

    @testset "is_eq_neq_comparison" begin
        for operator in ["==", "===", "≡", "!=", "≠", "!==", "≢"]
            @test is_eq_neq_comparison(make_node("a $operator b"))
        end
        # `f(==, NaN)` has three children and an `==`, but it is not a comparison.
        for code in ["a < b", "a + b", "a .== b", "f(==, NaN)", "f(a, b)", "a == b == c", "a"]
            @test !is_eq_neq_comparison(make_node(code))
        end
    end

    @testset "is_equality_comparison" begin
        for operator in ["==", "!=", "≠"]
            @test is_equality_comparison(make_node("a $operator b"))
        end
        for code in ["a === b", "a !== b", "a ≡ b", "a ≢ b", "a .== b", "a < b", "a == b == c"]
            @test !is_equality_comparison(make_node(code))
        end
    end

    @testset "is_boolean_operator" begin
        # The kind is `&&` or `||`, also when it is a chain, parenthesized or broadcast.
        for code in ["a && b", "a || b", "a && b || c", "a || b && c", "(a && b)", "a .&& b",
                     "a .|| b"]
            @test is_boolean_operator(make_node(code))
        end
        # The bitwise operators are calls, and an operator inside another node does not count
        # for that node.
        for code in ["a & b", "a | b", "!a", "a", "a = b", "a ? b : c", "f(a && b)",
                     "if a && b end"]
            @test !is_boolean_operator(make_node(code))
        end
        # It is a property of the node, which can be a green node as well.
        @test is_boolean_operator(make_node("a && b").raw)
        @test !is_boolean_operator(make_node("a & b").raw)
    end

    @testset "infix_operands" begin
        @test map(sourcetext, infix_operands(make_node("a |> f"))) == ["a", "f"]
        @test map(sourcetext, infix_operands(make_node("a .|> f"))) == ["a", "f"]
        @test isempty(infix_operands(make_node("f(a)")))
        @test isempty(infix_operands(make_node("a + b + c")))
    end

    @testset "infix_operands of boolean operators" begin
        # The operator is a token and not a child, but the operands are still the two children.
        @test texts(infix_operands(make_node("a && b"))) == ["a", "b"]
        @test texts(infix_operands(make_node("a || b"))) == ["a", "b"]
        @test texts(infix_operands(make_node("a .&& b"))) == ["a", "b"]
        # Parentheses, line breaks and comments around the operator do not matter.
        @test texts(infix_operands(make_node("(a) && (b)"))) == ["a", "b"]
        @test texts(infix_operands(make_node("a &&\n b"))) == ["a", "b"]
        @test texts(infix_operands(make_node("a && # comment\n b"))) == ["a", "b"]
        # Only the outermost operator is split.
        @test texts(infix_operands(make_node("a && b || c"))) == ["a && b", "c"]
        @test texts(infix_operands(make_node("a && (b || c)"))) == ["a", "b || c"]
        # Other nodes with an operator inside have no operands.
        @test isempty(infix_operands(make_node("a ? b : c")))
        @test isempty(infix_operands(make_node("f(a && b)")))
        @test isempty(infix_operands(make_node("a")))
    end

    @testset "infix_operands of a malformed boolean operator" begin
        # After a syntax error, the operator can be a leaf without operands. It has none.
        descendants(node) = vcat(node, [descendants(c) for c in something(children(node), [])]...)
        tree = parseall(SyntaxNode, "&& b"; ignore_errors=true)
        operator = only(filter(is_boolean_operator, descendants(tree)))
        @test numchildren(operator) == 0
        @test isempty(infix_operands(operator))
        # A missing right operand is an error node, so there are still two operands.
        @test length(infix_operands(parseall(SyntaxNode, "a &&"; ignore_errors=true)[1])) == 2
    end

    @testset "chained_operators" begin
        # `a |> f |> g` is `(a |> f) |> g`: the head first, then the operators in its operands.
        chain = make_node("a |> f |> g")
        @test map(sourcetext, chained_operators(chain, is_pipe)) == ["a |> f |> g", "a |> f"]
        # `|>` and `.|>` are the same operator for the chain.
        @test length(chained_operators(make_node("a |> f .|> g |> h"), is_pipe)) == 3
        # Parentheses are not part of the syntax tree.
        @test length(chained_operators(make_node("a |> (f |> g)"), is_pipe)) == 2
        # A node that is not a chained operator has no chain.
        @test isempty(chained_operators(make_node("f(a)"), is_pipe))
        @test isempty(chained_operators(make_node("a + b"), is_pipe))
        # An operator inside a call forms a chain of its own.
        call = make_node("f(a |> g |> h) |> i")
        @test length(chained_operators(call, is_pipe)) == 1
        inner = children(children(call)[1])[2]
        @test length(chained_operators(inner, is_pipe)) == 2
    end

    @testset "is_chain_head" begin
        chain = make_node("a |> f |> g")
        @test is_chain_head(chain, is_pipe)
        @test !is_chain_head(children(chain)[1], is_pipe)  # `a |> f` is an operand.
        @test !is_chain_head(make_node("f(a)"), is_pipe)
        # The pipe in a call argument is a head, since its parent is the call.
        call = make_node("f(a |> g) |> h")
        @test is_chain_head(call, is_pipe)
        @test is_chain_head(children(children(call)[1])[2], is_pipe)
    end

    @testset "leftmost_operand" begin
        @test sourcetext(leftmost_operand(make_node("a |> f |> g"), is_pipe)) == "a"
        @test sourcetext(leftmost_operand(make_node("a .|> f |> g"), is_pipe)) == "a"
        @test sourcetext(leftmost_operand(make_node("a |> (f |> g)"), is_pipe)) == "a"
        @test sourcetext(leftmost_operand(make_node("f(a) |> g |> h"), is_pipe)) == "f(a)"
        # Without a chain, the node itself is the first operand.
        @test sourcetext(leftmost_operand(make_node("f(a)"), is_pipe)) == "f(a)"
    end

    @testset "chains of boolean operators" begin
        # Both `&&` and `||` are in the chain, since they are boolean operators.
        @test texts(chained_operators(make_node("a && b && c"), is_boolean_operator)) ==
            ["a && b && c", "b && c"]
        @test texts(chained_operators(make_node("a && b || c"), is_boolean_operator)) ==
            ["a && b || c", "a && b"]
        @test texts(chained_operators(make_node("(a || b) && c"), is_boolean_operator)) ==
            ["(a || b) && c", "a || b"]
        # The comparison operands are not chained, and neither is a call argument.
        @test length(chained_operators(make_node("a == b && c"), is_boolean_operator)) == 1
        @test length(chained_operators(make_node("f(a && b) && c"), is_boolean_operator)) == 1
        @test isempty(chained_operators(make_node("a == b"), is_boolean_operator))

        chain = make_node("a && b || c")
        @test is_chain_head(chain, is_boolean_operator)
        @test !is_chain_head(children(chain)[1], is_boolean_operator)
        @test !is_chain_head(make_node("a & b"), is_boolean_operator)
        # The condition of an `if` is the head of its own chain.
        condition = children(make_node("if a && b end"))[1]
        @test is_chain_head(condition, is_boolean_operator)

        @test sourcetext(leftmost_operand(chain, is_boolean_operator)) == "a"
        @test sourcetext(leftmost_operand(make_node("f(a && b) && c"), is_boolean_operator)) ==
            "f(a && b)"
    end

    @testset "is_function_call" begin
        # The calls of a function, whichever way the function is named or called.
        for code in ["f(a)", "f()", "Base.f(a)", "a.b.f(c)", "T{Int}(a)", "f(a)(b)", "f.(a)",
                     "Base.f.(a)", "+(a, b)", "f(a; b=1)", "f(a) do b end"]
            @test is_function_call(make_node(code))
        end
        # The operators are calls in the syntax tree, but they are not function calls.
        @test kind(make_node("a + b")) == K"call"
        for code in ["a + b", "a == b", "a < b", "a in b", "a isa T", "a .+ b", "a .> b", "a:b",
                     "!a", "-a", "a'", "a |> f", "a ∈ b"]
            @test !is_function_call(make_node(code))
        end
        # The functions that have an operator spelling are written as operators too.
        for code in ["isa(a, T)", "in(a, b)"]
            @test kind(make_node(code)) == K"call"
            @test !is_function_call(make_node(code))
        end
        # But only the plain name: a qualified one, a method of a field, a broadcast, and
        # the other functions that are like operators.
        for code in ["Base.isa(a, T)", "a.in(b)", "a.isa(b)", "isa.(a, T)", "in.(a, b)",
                     "isequal(a, b)", "isnothing(a)", "isempty(a)", "xor(a, b)"]
            @test is_function_call(make_node(code))
        end
        # What is not a call at all.
        for code in ["a", "1", "a.b", "a[b]", "a && b", "a || b", "(a, b)", "a = f(b)", "@f(a)",
                     "x -> f(x)"]
            @test !is_function_call(make_node(code))
        end
    end

    @testset "calls_function" begin
        # A call, or one anywhere in the code of the node.
        for code in ["f(a)", "!f(a)", "-f(a)", "a == f(b)", "f(a) == b", "a[f(b)]", "a.b[f(c)]",
                     "a && f(b)", "f(a) && b", "a && (b || c && f(d))", "(f(a), b)", "a ? f(b) : c",
                     "[f(a) for a in b]", "(f(a) for a in b)", "\"x \$(f(a))\"", "a = f(b)",
                     "a.b(c)", "f.(a)", "a && return f(b)", "x === nothing || g(x) > 0",
                     "begin; a; f(b) end", "g(x -> x, f(a))", "a == b ? c : d(e)"]
            @test calls_function(make_node(code))
        end
        # Operators are not functions, and neither are the functions written like them.
        for code in ["a", "1", "a + b", "a == b", "!a", "a && b", "a || !b || c", "a.b[c]",
                     "a in b && c isa T", "x > 1 && y < 2", "a .+ b", "a'", "[a for a in b]",
                     "\"x \$a\"", "a ? b : c", "a:b", "isa(a, T) && in(b, c)",
                     "!isa(a, T) || in(b, isa(c, T) ? d : e)"]
            @test !calls_function(make_node(code))
        end
        # Code that is only defined or built is not called.
        for code in ["x -> f(x)", "(x, y) -> f(x) + g(y)", "function (x) f(x) end", ":(f(x))",
                     "quote f(x) end", "@info f(x)", "@info(\"message\", f(x))",
                     "Base.@inbounds f(x)", "a && (x -> f(x))", "a && :(f(x))",
                     "a && @inbounds f(x)"]
            @test !calls_function(make_node(code))
        end
        # A call next to them, or around them, is a call.
        @test calls_function(make_node("isa(a, T) && f(b)"))
        @test calls_function(make_node("f(isa(a, T))"))
        @test calls_function(make_node("isa(f(a), T)"))
        # But a call around such code is a call.
        @test calls_function(make_node("map(x -> x, a)"))
        @test calls_function(make_node("eval(:(f(x)))"))
        @test calls_function(make_node("f(@m(a))"))
        # A call of an ignored function does not count, and its arguments still do. The
        # whole name has to be the same, with its module.
        ignored = ["f", "M.g"]
        for code in ["f(a)", "f.(a)", "M.g(a)", "f(M.g(a)) && b"]
            @test !calls_function(make_node(code), ignored)
        end
        for code in ["h(a)", "g(a)", "M.f(a)", "N.g(a)", "f(h(a))", "f(a) && h(b)"]
            @test calls_function(make_node(code), ignored)
        end
        # An error node in a broken expression is not a call.
        @test !calls_function(parseall(SyntaxNode, "a &&"; ignore_errors=true))
    end
end
