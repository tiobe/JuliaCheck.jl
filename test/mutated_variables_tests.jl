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
