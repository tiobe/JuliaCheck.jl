@testitem "Function arguments rule logs a semicolon without keyword arguments" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis
    using Base.CoreLogging: Debug

    checks = Analysis.Check[Analysis.FunctionArgumentsLowerSnakeCase.Check()]

    # The message of the log is built only when debug messages are shown, as with `--verbose`.
    @test_logs (:debug, r"childless \[parameters\]") min_level=Debug match_mode=:any begin
        Analysis.run_analysis(SourceFile("function f(x;) end"), checks)
    end
end

@testitem "Extraneous whitespace is not checked at a position without a node" begin
    using JuliaCheck: Analysis

    # `find_syntaxnode_at_position` gives `nothing` for a position outside the tree.
    @test !Analysis.AvoidExtraneousWhitespaceBetweenOpenAndCloseCharacters._should_check(nothing)
end

@testitem "Module import location says what it got instead of a module" begin
    using JuliaSyntax: SyntaxNode, SourceFile, parsestmt
    using JuliaCheck: Analysis

    node = parsestmt(SyntaxNode, "f(x)")
    context = Analysis.AnalysisContext(node, Analysis.GreenLeaf[])
    check = Analysis.ModuleImportLocation.Check()

    @test_throws "Expected a [module] node, got [call]." Analysis.ModuleImportLocation._check(
        check, context, node)
end
