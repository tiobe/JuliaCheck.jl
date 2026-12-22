@testitem "Module import location says what it got instead of a module" begin
    using JuliaSyntax: SyntaxNode, SourceFile, parsestmt
    using JuliaCheck: Analysis

    node = parsestmt(SyntaxNode, "f(x)")
    context = Analysis.AnalysisContext(node, Analysis.GreenLeaf[])
    check = Analysis.ModuleImportLocation.Check()

    @test_throws "Expected a [module] node, got [call]." Analysis.ModuleImportLocation._check(
        check, context, node)
end
