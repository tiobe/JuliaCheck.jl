# The line endings are written here, as Git would normalise the ones of a fixture file.
@testitem "NewlineAtFileEnd.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.NewlineAtFileEnd: Check

    function lines(text)
        source = SourceFile(text; filename="test_file.jl")
        return [v.linepos[1] for v in Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])]
    end

    # The line numbers count `\n` only: a file with `\r` alone is one line.
    for (newline, blank) in [("\n", 2), ("\r\n", 2), ("\r", 1)]
        @test lines("x = 1$newline") == []
        @test lines(newline) == []
        @test lines("x = 1$newline$newline") == [blank]
        @test lines("x = 1$newline \t$newline$newline") == [blank]
        @test lines("$newline$newline") == [blank]
    end
    @test lines("") == []
    @test lines("x = 1") == [1]
    @test lines("x = 1\n\n  ") == [3] # Missing newline: the only report
end

@testitem "No spaces are asked around a splat" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.SpaceAroundBinaryInfixOperators: Check

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])
    end

    for text in ["f(a...)", "g(x...) = 1", "v = [a...; b]", "t = (a..., b...)", "f(; k...)",
            "function f(first, rest...)\nend", "f((a .+ b)...)"]
        @test isempty(violations(text))
    end
    # The operators in what is splatted are still checked.
    @test length(violations("f((a+b)...)")) == 1
end

@testitem "Each white space is reported by one rule" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    brackets = "avoid-extraneous-whitespace-between-open-and-close-characters"
    commas = "single-space-after-commas-and-semicolons"
    operators = "space-around-binary-infix-operators"
    function reported_by(code)
        checks = Analysis.AbstractCheck[
            Analysis.AvoidExtraneousWhitespaceBetweenOpenAndCloseCharacters.Check(),
            Analysis.SingleSpaceAfterCommasAndSemicolons.Check(),
            Analysis.SpaceAroundBinaryInfixOperators.Check()]
        source = SourceFile(code; filename="test_file.jl")
        return [Analysis.id(v.check) for v in Analysis.run_analysis(source, checks)]
    end

    @test reported_by("x = f(a,  b)\n") == [commas]
    @test reported_by("z = (a ,b)\n") == [commas, commas]
    @test reported_by("z = [a  ; b]\n") == [commas]
    @test reported_by("y = Dict(:a  => 1)\n") == [operators]
    @test reported_by("y = f(; :a  => 1)\n") == [operators]

    # The space just inside a bracket is that of the bracket rule.
    @test reported_by("z = (a,  )\n") == [brackets]
    @test reported_by("f( ; a)\n") == [brackets]
    @test reported_by("y = spdiagm( 0 => x)\n") == [brackets]
    @test reported_by("x = ( a => b)\n") == [brackets]
    for code in ["f( a + b)", "f(a + b )", "v = x[ i+1]", "v = [ a && b]", "f( -a)",
            "f( x -> x)", "T = Foo{ S <: Real}", "f(; k=( a + b, c))"]
        @test reported_by(code) == [brackets]
    end

    # The bracket rule does not check the brackets of a macro call.
    @test reported_by("@m(a,  )\n") == [commas]
end
