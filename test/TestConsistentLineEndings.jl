#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files. The reason for this is to more easily insert non-standard line endings and
prevent these from being auto-converted out by e.g. Git or VSCode.
=#
@testitem "ConsistentLineEndings.jl" begin
    using .JuliaCheck.Analysis
    using .JuliaCheck.Output
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.ConsistentLineEndings: Check
    using IOCapture

    "Test files and corresponding expected output. Defined here and not in separate files so we can manipulate line endings more easily."
    const TEST_CASES = [
        """
        module ConsistentLineEndings

        using JuliaSyntax: SourceFile

        function init(this::Check, ctxt::AnalysisContext) # This is a CRLF:\r\nregister_syntaxnode_action(ctxt, is_toplevel, n -> check(this, ctxt, n))
        end

        function _check(this::Check, ctxt::AnalysisContext, n::SyntaxNode)
            println("Doing the thing")
        end # This is a CR:\rend # module ConsistentLineEndings

        end # module ConsistentLineEndings
        """ => """

        test_file.jl(5, 0):
        function init(this::Check, ctxt::AnalysisContext) # This is a CRLF:
        └─────────────────────────────────────────────────────────────────┘ ── Inconsistent line ending CRLF, should match rest of the file (LF).
        Make sure that the line endings are consistent within a file.
        Rule: consistent-line-endings. Severity: 7

        test_file.jl(11, 0):
        end # This is a CR:
        end # module ConsistentLineEndings
        └───────────────────────────────────────────────────┘ ── Inconsistent line ending CR, should match rest of the file (LF).
        Make sure that the line endings are consistent within a file.
        Rule: consistent-line-endings. Severity: 7
        """,
        """
        module ConsistentLineEndings\r
\r
        using JuliaSyntax: SourceFile\r
\r
        function init(this::Check, ctxt::AnalysisContext) # This is an LF:
            register_syntaxnode_action(ctxt, is_toplevel, n -> check(this, ctxt, n))\r
        end\r
\r
        function _check(this::Check, ctxt::AnalysisContext, n::SyntaxNode)\r
            println("Doing the thing")\r
        end # This is a CR:\rend # module ConsistentLineEndings\r
\r
        end # module ConsistentLineEndings\r
        """ => """

        test_file.jl(11, 0):
                end # This is a CR:
        end # module ConsistentLineEndings
        └───────────────────────────────────────────────────────────┘ ── Inconsistent line ending CR, should match rest of the file (CRLF).
        Make sure that the line endings are consistent within a file.
        Rule: consistent-line-endings. Severity: 7

        test_file.jl(5, 0):
                function init(this::Check, ctxt::AnalysisContext) # This is an LF:
        └────────────────────────────────────────────────────────────────────────┘ ── Inconsistent line ending LF, should match rest of the file (CRLF).
        Make sure that the line endings are consistent within a file.
        Rule: consistent-line-endings. Severity: 7
        """
    ]

    function test(text::AbstractString, exp::AbstractString)::Nothing
        checks::Vector{Analysis.AbstractCheck} = [Check()]
        source = SourceFile(text; filename="test_file.jl")
        printer = JuliaCheck.Output.select_violation_printer("highlighting")
        output_file_arg = ""
        result = IOCapture.capture() do
            violations = Analysis.run_analysis(source, checks)
            print_violations(printer, output_file_arg, violations)
        end
        @test replace(result.output, r"\r\n?" => "\n") == exp # In the output, we do not need to compare line endings
        return nothing
    end

    for (text, exp) in TEST_CASES
        test(text, exp)
    end

    @testset "empty lines and file boundaries" begin
        # Leading LF in an otherwise CRLF file.
        v1 = Analysis.run_analysis(SourceFile("\nx = 1\r\ny = 2\r\n"; filename="test_file.jl"), Analysis.AbstractCheck[Check()])
        @test length(v1) == 1
        @test v1[1].linepos == (1, 0)

        # Empty LF line after CRLF should report line 2, not line 1.
        v2 = Analysis.run_analysis(SourceFile("a = 1\r\n\nb = 2\r\n"; filename="test_file.jl"), Analysis.AbstractCheck[Check()])
        @test length(v2) == 1
        @test v2[1].linepos == (2, 0)

        # Trailing CR at EOF in an otherwise LF file.
        v3 = Analysis.run_analysis(SourceFile("a = 1\nb = 2\r"; filename="test_file.jl"), Analysis.AbstractCheck[Check()])
        @test length(v3) == 1
        @test v3[1].linepos == (2, 0)
    end
end
