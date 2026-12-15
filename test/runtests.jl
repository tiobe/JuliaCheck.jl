using Test: @test #, @testset
using TestItems: @testitem
using TestItemRunner
using JuliaCheck

@testitem "Symbols Table tests" begin
    using JuliaSyntax: GreenNode, Kind, @K_str, SyntaxNode, parsestmt,
        JuliaSyntax as JS
    include("../src/Properties.jl")
    include("../src/TypeHelpers.jl")
    include("../src/SyntaxNodeHelpers.jl")
    include("../src/SymbolTable.jl"); using .SymbolTable: _is_declared_in_current_scope,
        _declare!, _enter_module!, enter_main_module!, _enter_scope!,
        exit_module!, exit_main_module!, _exit_scope!, is_declared, is_global, SymbolTableStruct

    make_node(input::String)::SyntaxNode = parsestmt(SyntaxNode, input)

    # Ensure we always start from a clean symbol table.
    # If run multiple times, contents of the symbol table are not as expected.
    table = SymbolTableStruct()

    # Add some identifiers to Main module, global scope
    enter_main_module!(table)
    x = make_node("x")
    y = make_node("y")
    _declare!(table, x)
    _declare!(table, y)

    # Push a new scope in Main module
    # State expectations:
    # Symbol Table State:
    #    Module stack (1 modules):
    #        [1] Module: Main <- current
    #            Scope stack (2 scopes):
    #                [1] Scope: {z, x} <- current
    #                [2] Scope (global): {y, x}
    _enter_scope!(table)
    z = make_node("z")
    _declare!(table, z)
    _declare!(table, x)

    @test is_declared(table, x)
    @test is_declared(table, y)
    @test is_declared(table, z)
    @test ! is_declared(table, make_node("w"))
    @test is_global(table, x)  # This might not be valid in the future, since 'x' is shadowed
    @test is_global(table, y)
    @test ! is_global(table, z)

    # Push a new module, declare two more identifiers. These should be global to this module.
    # State expectations:
    # Symbol Table State:
    #    Module stack (2 modules):
    #        [1] Module: MyModule
    #            Scope stack (1 scopes):
    #                [1] Scope (global): {a, b} <- current
    #        [2] Module: Main <- current
    #            Scope stack (2 scopes):
    #                [1] Scope: {z, x} <- current
    #                [2] Scope (global): {y, x}

    _enter_module!(table, "MyModule")
    a = make_node("a")
    b = make_node("b")
    _declare!(table, a)
    _declare!(table, b)

    @test is_declared(table, a)
    @test is_declared(table, b)

    @test _is_declared_in_current_scope(table, a)
    @test _is_declared_in_current_scope(table, b)

    @test !_is_declared_in_current_scope(table, x)
    @test !_is_declared_in_current_scope(table, y)
    @test !_is_declared_in_current_scope(table, z)

    @test is_global(table, a)
    @test is_global(table, b)

    # Pop module
    # State expectations:
    # Symbol Table State:
    #    Module stack (1 modules):
    #        [1] Module: Main <- current
    #            Scope stack (2 scopes):
    #                [1] Scope: {z, x} <- current
    #                [2] Scope (global): {y, x}

    exit_module!(table)
    @test !is_declared(table, a)
    @test !is_declared(table, b)
    @test _is_declared_in_current_scope(table, x)
    @test is_declared(table, y)
    @test !_is_declared_in_current_scope(table, y)
    @test _is_declared_in_current_scope(table, z)

    # Pop scope in Main module, then exit the module itself.
    # State expectations:
    # Symbol Table State:
    #    Module stack (1 modules):
    #        [1] Module: Main <- current
    #            Scope stack (1 scopes):
    #                [1] Scope (global): {y, x} <- current

    _exit_scope!(table)
    @test is_declared(table, x)
    @test is_declared(table, y)
    @test !is_declared(table, z)

    # Finally, exit the main module, and nothing should be declared here anymore.
    exit_main_module!(table)
    @test !is_declared(table, x)
    @test !is_declared(table, y)
end

@testitem "Numbers" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    include("../src/Properties.jl"); using .Properties: get_number

    make_node(input::String)::SyntaxNode = parsestmt(SyntaxNode, input)
    @test get_number(make_node("4.493_775_893_684_088e16")) == 4.493775893684088e16
end

@testitem "Operator helpers" begin
    using JuliaSyntax: SyntaxNode, parsestmt, parseall, children, kind, numchildren, sourcetext,
        @K_str
    include("../src/Properties.jl"); using .Properties: infix_operator_name,
        is_boolean_operator, is_eq_neq_comparison
    include("../src/SyntaxNodeHelpers.jl"); using .SyntaxNodeHelpers: chained_operators,
        infix_operands, is_chain_head, leftmost_operand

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
end

@testitem "Operator token range" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    include("../src/WhitespaceHelpers.jl"); using .WhitespaceHelpers: operator_token_range

    make_node(input::String)::SyntaxNode = parsestmt(SyntaxNode, input)
    # The text of the operator token, or `nothing` if the node has none.
    function operator_text(code::String)::Union{String, Nothing}
        node = make_node(code)
        range = operator_token_range(node)
        return isnothing(range) ? nothing : String(node.source.code[range])
    end

    # The range is that of the token alone, not of the whitespace around it.
    @test operator_token_range(make_node("a && b")) == 3:4
    @test operator_token_range(make_node("a||b")) == 2:3
    @test operator_token_range(make_node("a  ||  b")) == 4:5
    @test operator_token_range(make_node("a = b")) == 3:3

    for (code, operator) in ["a && b" => "&&", "a || b" => "||", "a = b" => "=",
                             "a .&& b" => ".&&", "(a) && (b)" => "&&",
                             "a &&\n b" => "&&", "a && # comment\n b" => "&&"]
        @test operator_text(code) == operator
    end
    # Only the operator of the node itself counts, not the ones in its operands.
    @test operator_text("a && b && c") == "&&"
    @test operator_text("x = y && z") == "="

    # A node that has no operator token of its own kind has no range: an infix operator call has
    # the operator as a child node.
    for code in ["a + b", "f(a)", "a"]
        @test isnothing(operator_token_range(make_node(code)))
    end
end

@testitem "Green child ranges" begin
    using JuliaSyntax: SyntaxNode, parsestmt, kind, @K_str
    include("../src/WhitespaceHelpers.jl"); using .WhitespaceHelpers: green_child_ranges

    make_node(input::String)::SyntaxNode = parsestmt(SyntaxNode, input)
    # The predicate gets the green node, which has a kind but is not a syntax node.
    is_and(green) = kind(green) == K"&&"
    is_or(green) = kind(green) == K"||"
    is_any(green) = true
    # The source text of each range.
    function texts(code::String, is_wanted::Function)::Vector{String}
        node = make_node(code)
        return [String(node.source.code[range]) for range in green_child_ranges(node, is_wanted)]
    end

    @testset "ranges" begin
        @test green_child_ranges(make_node("a && b || c"), is_and) == [1:6]
        @test green_child_ranges(make_node("a || b && c"), is_and) == [6:11]
        # Several matches come in source order.
        @test green_child_ranges(make_node("a && b || c && d"), is_and) == [1:6, 11:16]
        @test texts("a && b || c && d", is_and) == ["a && b", "c && d"]
    end

    @testset "parentheses" begin
        # An operand between parentheses is a `parens` child, which is not the wanted kind.
        @test isempty(texts("(a && b) || c", is_and))
        @test isempty(texts("a || (b && c)", is_and))
        @test isempty(texts("(a && b) || (c && d)", is_and))
        # Parentheses around the whole node are not around its operand.
        @test texts("(a && b || c)", is_and) == ["a && b"]
        @test texts("((a && b) || c)", is_and) == String[]
    end

    @testset "only direct children" begin
        # The `d && e` is a child of the inner `||`, not of the outer one.
        @test texts("a && b || c || d && e", is_and) == ["a && b"]
        # An operator inside a call is not an operand of the node.
        @test isempty(texts("f(a && b) || c", is_and))
        # Only the wanted kind.
        @test isempty(texts("a && b || c", is_or))
    end

    @testset "only nodes" begin
        # The operands that are a single token are not nodes, and the operator is a token.
        @test isempty(texts("a && b", is_any))
        @test isempty(texts("a", is_any))
        @test texts("f(a) && g(b)", is_any) == ["f(a)", "g(b)"]
    end

    @testset "trivia before the operand" begin
        # The range starts at the code, not at the whitespace, newline or comment before it.
        @test green_child_ranges(make_node("a ||\n    b && c"), is_and) == [10:15]
        @test texts("a ||\n    b && c", is_and) == ["b && c"]
        @test texts("a || # comment\n    b && c", is_and) == ["b && c"]
        @test texts("a ||\n\n    # comment\n    b && c", is_and) == ["b && c"]
        @test texts("a || f(x) && c", is_and) == ["f(x) && c"]
        @test texts("a || # comment\n    (x) && c", is_and) == ["(x) && c"]
    end

    @testset "trivia inside the first node of the operand" begin
        # When the operand starts with an operator call, like the `x > 1` of `x > 1 && y`, or
        # with a unary operator, the trivia before it is inside that node and not in the
        # operand. The range must still start at the code.
        @test green_child_ranges(make_node("a || x > 1 && y"), is_and) == [6:15]
        @test texts("a || x > 1 && y", is_and) == ["x > 1 && y"]
        @test texts("a ||\n    x > 1 && y", is_and) == ["x > 1 && y"]
        @test texts("a || # comment\n    x > 1 && y", is_and) == ["x > 1 && y"]
        @test texts("a || !x && y", is_and) == ["!x && y"]
        @test texts("a || x isa T && y", is_and) == ["x isa T && y"]
        @test texts("a || x + y > 1 && z", is_and) == ["x + y > 1 && z"]
        @test texts("a || first(l) > 1 && last(l) < 9", is_and) == ["first(l) > 1 && last(l) < 9"]
    end
end

@testitem "Assignment helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, children, kind, @K_str
    include("../src/Properties.jl"); using .Properties: haschildren, is_assignment, is_named_union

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
        # The bare `=` token is a leaf, so it has no left and right side: it is not an assignment.
        # Treating it as one made the symbol table fail on `first(children(node))`.
        for code in [":(=)", "x = :(=)", "const x = :(=)"]
            token = last(equals_nodes(code))
            @test !haschildren(token)
            @test !is_assignment(token)
        end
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

@testitem "Struct and field helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, parsestmt, children, kind, @K_str
    include("../src/Properties.jl"); using .Properties: get_field_name, get_macro_name,
        get_struct_field_names, get_struct_fields, is_eval_call, is_interpolated, is_mutable_struct,
        is_quoted_code
    include("../src/SyntaxNodeHelpers.jl"); using .SyntaxNodeHelpers: find_descendants,
        get_assigned_field_names

    make_node(input::String)::SyntaxNode = parseall(SyntaxNode, input)
    struct_node(code::String) = first(find_descendants(n -> kind(n) == K"struct", make_node(code)))

    @testset "is_mutable_struct" begin
        for code in ["mutable struct Door end", "Base.@kwdef mutable struct Options\n retries::Int = 3\nend"]
            @test is_mutable_struct(struct_node(code))
        end
        for code in ["struct Door end", "Base.@kwdef struct Options\n retries::Int = 3\nend"]
            @test !is_mutable_struct(struct_node(code))
        end
        @test !is_mutable_struct(make_node("abstract type Container end"))
    end

    # The first statement of the code.
    statement(code::String) = first(children(make_node(code)))

    @testset "get_macro_name" begin
        # The name is the same with and without the module that qualifies it.
        for (code, name) in ["@eval f()" => "@eval", "Base.@eval f()" => "@eval",
                             "Core.@eval f()" => "@eval", "@atomic count::Int" => "@atomic",
                             "Base.@atomic count::Int" => "@atomic",
                             "Base.Threads.@spawn work()" => "@spawn", "@inbounds x[1] = 2" => "@inbounds"]
            @test get_macro_name(statement(code)) == name
        end
        # Not a macro call.
        for code in ["f(x)", "x = 1", "Base.f(x)", "x"]
            @test isnothing(get_macro_name(statement(code)))
        end
    end

    @testset "is_eval_call" begin
        for code in ["@eval struct Point end", "Base.@eval struct Point end", "Core.@eval f()"]
            @test is_eval_call(statement(code))
        end
        # Another macro, a function, and a name that only starts like `@eval`.
        for code in ["@evalpoly x 1 2", "eval(:(x + 1))", "Base.eval(m, :(x + 1))", "@inbounds x[1] = 2"]
            @test !is_eval_call(statement(code))
        end
    end

    @testset "is_quoted_code" begin
        for code in ["quote\n x = 1\nend", ":(x = 1)", "@eval x = 1", "Base.@eval x = 1",
                     "Core.@eval struct Generated end"]
            @test any(is_quoted_code, find_descendants(_ -> true, make_node(code)))
        end
        for code in ["x = 1", "@inbounds x = 1", "function f()\n x = 1\nend", "@evalpoly x 1 2"]
            @test !any(is_quoted_code, find_descendants(_ -> true, make_node(code)))
        end
    end

    @testset "is_interpolated" begin
        # The identifier `name` in the code, and whether it is part of an interpolation.
        interpolated(code::String, name::String) = is_interpolated(first(find_descendants(
            n -> kind(n) == K"Identifier" && string(n) == name, make_node(code))))
        @test interpolated("struct \$T end", "T")
        @test interpolated("struct \$(Symbol(prefix, \"Point\")) end", "Symbol")
        @test interpolated("@generate mutable struct \$T\n x::Int\nend", "T")
        @test !interpolated("struct Point end", "Point")
        @test !interpolated("struct Point\n x::Int\nend", "x")
    end

    @testset "get_struct_fields" begin
        fields = get_struct_fields(struct_node("""
            mutable struct Employee
                "The badge number."
                badge::Int
                const name
                @atomic visits::Int
                Employee() = new(0, "", 0)
                function Employee(badge)
                    new(badge, "", 0)
                end
            end"""))
        # The docstring is stripped and the inner constructors are left out.
        @test kind.(fields) == [K"::", K"const", K"macrocall"]
    end

    @testset "get_field_name" begin
        field_name(code::String) = get_field_name(first(get_struct_fields(struct_node(code))))
        for (declaration, name) in ["badge::Int" => "badge", "visits" => "visits",
                                    "\"The badge.\" badge::Int" => "badge", "const badge::Int" => "badge",
                                    "\"The badge.\" const badge" => "badge", "@atomic badge::Int" => "badge",
                                    "badge::Int = 1" => "badge", "const badge::Int = 1" => "badge",
                                    # `var"..."` writes a name that is not an identifier.
                                    "var\"odd name\"::Int" => "odd name", "const var\"odd name\"" => "odd name",
                                    "@atomic var\"odd name\"::Int" => "odd name"]
            # The result is the identifier node itself, so a violation can point at it.
            node = field_name("mutable struct Employee\n $declaration\nend")
            @test kind(node) == K"Identifier"
            @test string(node) == name
        end
        # A macro call without a declaration has no name.
        @test isnothing(field_name("mutable struct Employee\n @badge\nend"))
    end

    @testset "get_struct_field_names" begin
        field_names(code::String) = get_struct_field_names(struct_node(code))
        @test field_names("struct Point\n x\n y::Int\n tags::Vector{T}\nend") == ["x", "y", "tags"]
        @test field_names("struct Door end") == []
        # A docstring, `const`, `@atomic` and a default value do not hide the name.
        @test field_names("mutable struct Employee\n \"The badge.\" badge::Int\n const name\n @atomic visits::Int\nend") ==
            ["badge", "name", "visits"]
        @test field_names("Base.@kwdef mutable struct Options\n retries::Int = 3\n verbose = false\n const port::Int = 80\nend") ==
            ["retries", "verbose", "port"]
        # Inner constructors are not fields.
        @test field_names("struct Point\n x::Int\n Point() = new(0)\n function Point(x)\n new(x)\n end\nend") ==
            ["x"]
        # `var"..."` writes a name that is not an identifier.
        @test field_names("struct Odd\n var\"odd name\"::Int\n var\"plain\"\n x\nend") ==
            ["odd name", "plain", "x"]
    end

    @testset "get_assigned_field_names" begin
        # The left-hand side of the assignment.
        assigned(code::String) = get_assigned_field_names(first(children(parsestmt(SyntaxNode, code))))
        @test assigned("point.x = 1") == ["x"]
        @test assigned("point.x::Int = 1") == ["x"]
        @test assigned("point.x, line.slope, total = 1, 2, 3") == ["x", "slope"]
        @test assigned("(point.x, (line.slope, total)) = (1, (2, 3))") == ["x", "slope"]
        # A splat in the targets assigns the field as well, as in `(first, point.rest...) = values`.
        @test assigned("(point.x, line.rest...) = (1, 2, 3)") == ["x", "rest"]
        @test assigned("(total, point.rest...) = (1, 2, 3)") == ["rest"]
        @test isempty(assigned("(total, rest...) = (1, 2, 3)"))
        # Not a field: a variable, or the contents of a field. `point.origin.x = 1` assigns
        # `x` of the origin, not `origin`.
        @test isempty(assigned("total = 1"))
        @test isempty(assigned("point.coordinates[1] = 1"))
        @test assigned("point.origin.x = 1") == ["x"]
        # `point.:x` and `point.var"x"` are the same field as `point.x`: the name is wrapped in a
        # `quote` or a `var` node.
        @test assigned("point.:x = 1") == ["x"]
        @test assigned("point.var\"x\" = 1") == ["x"]
        @test assigned("point.var\"odd name\" = 1") == ["odd name"]
        @test assigned("point.:x, line.var\"slope\" = 1, 2") == ["x", "slope"]
        # A name that is computed is not a name.
        @test isempty(assigned("point.:(x + 1) = 1"))
        @test isempty(assigned("point.\$name = 1"))
    end
end

@testitem "prefer-immutable-structs needs-mutability functions" begin
    import IOCapture

    "The number of reports of `prefer-immutable-structs` in `code`."
    function reports(code::String)::Int
        mktempdir() do dir
            file = joinpath(dir, "Example.jl")
            write(file, code)
            result = IOCapture.capture() do
                JuliaCheck.main(["--enable", "prefer-immutable-structs", "--", file])
            end
            return count("Rule: prefer-immutable-structs.", result.output)
        end
    end

    counter = "mutable struct Counter\n    n::Int\nend\n"
    # The control: nothing in the file changes the field, so the struct is reported.
    @test reports(counter) == 1

    # Each of these changes a field, or needs a mutable object, without the syntax
    # `counter.n = value`, and none of them needs an `@atomic` field. Any of them exempts the
    # file. One file for each name, as a file with one of them is not checked at all.
    names = ["setfield!", "modifyfield!", "swapfield!", "replacefield!", "setfieldonce!",
             "setproperty!", "modifyproperty!", "swapproperty!", "replaceproperty!",
             "setpropertyonce!", "finalizer", "pointer_from_objref"]
    @testset "$name" for name in names
        @test reports(counter * "$name(Counter(1), :n, 2)\n") == 0
        @test reports(counter * "Base.$name(Counter(1), :n, 2)\n") == 0
    end
end

@testitem "Violation Printers" begin
    import IOCapture

    normalize(text) = strip(replace(text, "\r\n" => "\n", "\\" => "/")) * "\n"
    cd("res") do
        printers = JuliaCheck.Output.get_available_printers()
        @test length(printers) >= 3
        @testset for printer in printers
            printer_cmd = JuliaCheck.Output.shorthand(printer)
            printer_file = "ViolationPrinter-$(printer_cmd).out"
            val_file = "ViolationPrinter-$(printer_cmd).val"
            args = [
                "--output",
                printer_cmd,
                "--outputfile",
                printer_file,
                "--enable",
                "do-not-set-variables-to-inf",
                "do-not-set-variables-to-nan",
                "--",
                "ViolationPrinters/file_1.jl",
                "ViolationPrinters/file_2.jl",
            ]
            result = IOCapture.capture() do
                JuliaCheck.main(args)
            end
            actual::String = normalize(result.output)
            actualfile::String = val_file * ".actual"
            expected::String = normalize(read(val_file, String))

            if actual == expected
                if isfile(actualfile)
                    rm(actualfile)
                end
            else
                write(actualfile, actual)
            end
            @test actual == expected

            if JuliaCheck.Output.requiresfile(printer)
                expected_output_file = "ViolationPrinter-$(printer_cmd).out.val"
                file_output = normalize(read(printer_file, String))
                expected_output = normalize(read(expected_output_file, String))
                @test file_output == expected_output
            end
        end
    end
end

@testitem "Golden File Tests" begin
    import IOCapture

    function get_test_files(checkfile_name::AbstractString)::Vector{String}
        if isdir(checkfile_name)
            files = map(relpath -> joinpath(checkfile_name, relpath), filter(endswith(".jl"), [f for (_, _, fs) in walkdir(checkfile_name) for f in fs]))
            return files
        else
            return [checkfile_name]
        end
    end

    normalize(text) = strip(replace(text, "\r\n" => "\n", "\\" => "/")) * "\n"
    camel_to_kebab(s::String) = lowercase(replace(s, r"(?<!^)([A-Z])" => s"-\1"))

    all_checks = filter(f -> !startswith(f, "_") && endswith(f, ".jl"), map(basename, readdir(joinpath(dirname(@__DIR__), "checks"))))

    # cd into res so that '>> Processing file 'SingleModuleFile.jl'...' does not change to
    # '>> Processing file 'res/SingleModuleFile.jl'...'
    cd("res") do
        @testset for check in all_checks
            testfiles = get_test_files(basename(check))
            @testset for testfile in testfiles
                valfile = splitext(testfile)[1] * ".val"

                if !isfile(valfile)
                    throw("Missing .val file: $valfile")
                end
                checkname = camel_to_kebab(splitext(basename(check))[1])
                expected::String = normalize(read(valfile, String))
                args = ["--enable", checkname, "--", testfile]
                result = IOCapture.capture() do
                    JuliaCheck.main(args)
                end
                actual = normalize(result.output)
                actualfile::String = valfile * ".actual"
                if actual == expected
                    if isfile(actualfile)
                        rm(actualfile)
                    end
                else
                    write(actualfile, actual)
                end
                @test actual == expected
            end
        end
    end
end

@testitem "JuliaCheck self" begin
    import IOCapture
    isjuliafile = f -> endswith(f, ".jl")
    files = collect(Iterators.flatten(map(
        dir -> filter(isjuliafile, readdir(joinpath(dirname(@__DIR__), dir), join=true)),
        ["checks", "src", joinpath("src", "printers")]
    )))

    args = ["--"]
    for file in files
        push!(args, file)
    end

    @test length(files) >= 1
    result = IOCapture.capture() do
        JuliaCheck.main(args)
    end
    out_file = joinpath(@__DIR__, "JuliaCheck-self.out")
    write(out_file, result.output)
    println("Finished analyzing $(length(files)) files. Wrote result to $out_file.")
end


@run_package_tests
