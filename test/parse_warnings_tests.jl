using TestItems: @testitem

@testitem "A file with a warning of the parser is checked" begin
    using JuliaSyntax: ParseError, SourceFile
    using JuliaCheck: Analysis

    function lines_reported(code::String)::Vector{Int}
        check = Analysis.FunctionIdentifiersInLowerSnakeCase.Check()
        violations = Analysis.run_analysis(SourceFile(code), Analysis.Check[check])
        return [violation.linepos[1] for violation in violations]
    end

    # The parentheses around `~` are not needed, which the parser warns about.
    @test lines_reported("import .Base: +, (~)\nBadName() = 1\n") == [2]
    # A file that cannot be parsed is still refused.
    @test_throws ParseError lines_reported("x = (\n")
end
