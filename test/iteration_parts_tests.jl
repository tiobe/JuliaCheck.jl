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
