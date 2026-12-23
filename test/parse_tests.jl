using TestItems: @testitem

@testitem "A file that cannot be parsed does not stop the check of the others" begin
    using IOCapture
    using JuliaCheck: JuliaCheck

    rule = "function-identifiers-in-lower-snake-case"
    mktempdir() do dir
        broken = joinpath(dir, "broken.jl")
        good = joinpath(dir, "good.jl")
        output = joinpath(dir, "findings.json")
        write(broken, "x = (\n")
        write(good, "BadName() = 1\n")
        arguments = ["--enable", rule, "--output", "json", "--outputfile", output]

        run = IOCapture.capture() do
            JuliaCheck.main([broken, good, arguments...])
        end

        @test run.value == 1
        @test occursin("cannot parse '$broken'", run.output)
        @test occursin("BadName", read(output, String))

        run = IOCapture.capture() do
            JuliaCheck.main([good, arguments...])
        end
        @test isnothing(run.value)
    end
end

@testitem "A file with a warning of the parser is checked" begin
    using JuliaSyntax: ParseError, SourceFile
    using JuliaCheck: Analysis

    function lines_reported(code::String)::Vector{Int}
        check = Analysis.FunctionIdentifiersInLowerSnakeCase.Check()
        violations = Analysis.run_analysis(SourceFile(code), Analysis.AbstractCheck[check])
        return [violation.linepos[1] for violation in violations]
    end

    # The parentheses around `~` are not needed, which the parser warns about.
    @test lines_reported("import .Base: +, (~)\nBadName() = 1\n") == [2]
    # A file that cannot be parsed is still refused.
    @test_throws ParseError lines_reported("x = (\n")
end
