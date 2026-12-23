@testitem "Function arguments rule logs a semicolon without keyword arguments" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis
    using Base.CoreLogging: Debug

    checks = Analysis.AbstractCheck[Analysis.FunctionArgumentsLowerSnakeCase.Check()]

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

@testitem "A module name that is not an identifier" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    function reports(code::String)::Vector{String}
        checks = Analysis.AbstractCheck[
            Analysis.ModuleNameCasing.Check(),
            Analysis.ModuleEndComment.Check(),
            Analysis.IndentationOfModules.Check(),
        ]
        violations = Analysis.run_analysis(SourceFile(code), checks)
        return [Analysis.id(v.check) for v in violations]
    end

    # A computed name is not known, so its casing and the end comment are not judged.
    @test isempty(reports("module \$name\nend # module"))
    @test reports("module \$name\nend") == ["module-end-comment"]
    @test reports("module \$name\n    x\nend # module") == ["indentation-of-modules"]
    # `var"..."` is a way to write a name, which is judged as usual.
    @test isempty(reports("module var\"Name\"\nend # module Name"))
    @test reports("module var\"a(b\"\nend # module a(b") == ["module-name-casing"]
    @test reports("module var\"Name\"\nend # module Other") == ["module-end-comment"]

    # The file is `Name.jl`.
    function file_reports(code::String)::Vector{String}
        source = SourceFile(code; filename="Name.jl")
        checks = Analysis.AbstractCheck[Analysis.SingleModuleFile.Check()]
        return [v.msg for v in Analysis.run_analysis(source, checks)]
    end
    @test isempty(file_reports("module var\"Name\"\nend"))
    @test isempty(file_reports("module \$name\nend"))
    @test file_reports("module var\"Other\"\nend") ==
        ["Module name Other should match its file name: Name."]
end
