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

@testitem "Infix operator range" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    include("../src/WhitespaceHelpers.jl"); using .WhitespaceHelpers: infix_operator_range

    make_node(input::String)::SyntaxNode = parsestmt(SyntaxNode, input)
    # The text of the operator, or `nothing` if the node has none.
    function operator_text(code::String)::Union{String, Nothing}
        node = make_node(code)
        range = infix_operator_range(node)
        return isnothing(range) ? nothing : String(node.source.code[range])
    end

    # The range is that of the token alone, not of the whitespace around it.
    @test infix_operator_range(make_node("a <: b")) == 3:4
    @test infix_operator_range(make_node("a<:b")) == 2:3
    @test infix_operator_range(make_node("a  <:  b")) == 4:5
    @test infix_operator_range(make_node("a >: b")) == 3:4

    # Unlike `operator_token_range`, the token does not need to be of the kind of the node:
    # the `<:` of `a <: b` is an identifier. Parentheses, line breaks and comments around the
    # operator do not matter.
    for (code, operator) in ["a <: b" => "<:", "(a) <: (b)" => "<:", "a <:\n b" => "<:",
                             "a <: # comment\n b" => "<:", "a <: b where c" => "<:",
                             "a + b" => "+", "a && b" => "&&"]
        @test operator_text(code) == operator
    end
    # Only the operator of the node itself counts, not the ones in its operands.
    @test operator_text("a <: b <: c") === nothing  # A chain is a `comparison` of five parts.
    @test operator_text("x = a <: b") == "="
    @test operator_text("(a <: b) <: c") == "<:"
    @test infix_operator_range(make_node("(a <: b) <: c")) == 10:11

    # A node that is not an infix operator has no range: a unary operator has one operand, a call
    # or an index has more than two parts, and a leaf has none.
    for code in ["<:b", "f(a)", "f(a, b)", "T{<:B}", "(<:)(A, B)", "a"]
        @test isnothing(infix_operator_range(make_node(code)))
    end
end

@testitem "Follows comma" begin
    include("../src/WhitespaceHelpers.jl"); using .WhitespaceHelpers: follows_comma

    # The index is that of the byte after the comma, which is where the whitespace starts.
    @test follows_comma("f(a, b)", 5)
    @test follows_comma("f(a,b)", 5)
    @test follows_comma("f(a,\n b)", 5)
    # Not after a comma, also when a comma is further back.
    @test !follows_comma("f(a, b)", 4)
    @test !follows_comma("f(a, b)", 6)
    @test !follows_comma("f(a)", 3)
    @test !follows_comma("f(a;b)", 5)
    # There is no character before the first one, and none in an empty text.
    @test !follows_comma(",a", 1)
    @test !follows_comma("", 1)
    # The index is a byte index: the `é` takes two bytes, so the comma is at byte 5.
    @test follows_comma("f(é, b)", 6)
    @test !follows_comma("f(é, b)", 3)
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
