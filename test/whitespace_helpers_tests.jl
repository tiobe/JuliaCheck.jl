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
