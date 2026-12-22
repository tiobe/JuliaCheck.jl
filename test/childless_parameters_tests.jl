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
