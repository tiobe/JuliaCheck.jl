# The line endings are written here, as Git would normalise the ones of a fixture file.
@testitem "NewlineAtFileEnd.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.NewlineAtFileEnd: Check

    function lines(text)
        source = SourceFile(text; filename="test_file.jl")
        return [v.linepos[1] for v in Analysis.run_analysis(source, Analysis.Check[Check()])]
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
