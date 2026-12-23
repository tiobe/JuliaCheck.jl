@testitem "Annotation at the end of a line" begin
    using JuliaCheck.AnnotationHelpers: silenced_rules

    @test silenced_rules("x = 1  # juliacheck: ignore rule-a\ny = 2\n") ==
        Dict(1 => Set(["rule-a"]))
    @test silenced_rules("a\nx = 1 #= juliacheck: ignore rule-a =#\n") ==
        Dict(2 => Set(["rule-a"]))
    @test silenced_rules("#= juliacheck: ignore rule-a =# x = 1\ny = 2\n") ==
        Dict(1 => Set(["rule-a"]))
end

@testitem "Annotation on a line of its own" begin
    using JuliaCheck.AnnotationHelpers: silenced_rules

    @test silenced_rules("# juliacheck: ignore rule-a\nx = 1\ny = 2\n") ==
        Dict(2 => Set(["rule-a"]))
    # Blank lines and comments are skipped, also a block comment.
    code = "# juliacheck: ignore rule-a\n\n# why\n#=\nmore\n=#\n    x = 1\n"
    @test silenced_rules(code) == Dict(7 => Set(["rule-a"]))
    # Two annotations for one line.
    code = """
    # juliacheck: ignore rule-a
    # juliacheck: ignore rule-b
    x = 1 # juliacheck: ignore rule-c
    """
    @test silenced_rules(code) == Dict(3 => Set(["rule-a", "rule-b", "rule-c"]))
    # No code follows.
    @test isempty(silenced_rules("x = 1\n# juliacheck: ignore rule-a\n"))
end

@testitem "Spelling of an annotation" begin
    using JuliaCheck.AnnotationHelpers: silenced_rules

    ids(comment) = get(silenced_rules("x = 1 $comment\n"), 1, Set{String}())

    several = Set(["rule-a", "rule-b", "rule-c"])
    @test ids("# juliacheck: ignore rule-a rule-b  rule-c") == several
    @test ids("#juliacheck:ignore rule-a") == Set(["rule-a"])
    @test ids("## JuliaCheck : Ignore rule-a") == Set(["rule-a"])
    @test ids("# juliacheck: ignore rule-a -- not a rule") == Set(["rule-a"])
    @test ids("# juliacheck: ignore rule-a # not a rule") == Set(["rule-a"])
    @test isempty(ids("# juliacheck: ignore"))
    @test isempty(ids("# juliacheck: ignorerule-a"))
    @test isempty(ids("# juliacheck: rule-a"))
    @test isempty(ids("# see juliacheck: ignore rule-a"))
end

@testitem "Text that is not an annotation comment" begin
    using JuliaCheck.AnnotationHelpers: silenced_rules

    @test isempty(silenced_rules("x = \"# juliacheck: ignore rule-a\"\n"))
    @test isempty(silenced_rules("\"\"\"\n# juliacheck: ignore rule-a\n\"\"\"\nf() = 1\n"))
    @test isempty(silenced_rules("#=\njuliacheck: ignore rule-a\n=#\nx = 1\n"))
    # Every line of a string that covers several has code.
    code = "x = \"\"\"\n    text\n    \"\"\" # juliacheck: ignore rule-a\ny = 2\n"
    @test silenced_rules(code) == Dict(3 => Set(["rule-a"]))
    # Code that does not parse, and characters of more than one byte.
    code = "x = \"é\" # juliacheck: ignore rule-a\n("
    @test silenced_rules(code) == Dict(1 => Set(["rule-a"]))
    @test isempty(silenced_rules(""))
end

@testitem "Annotations silence the named rules" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    code = """
    BadName() = 1 # juliacheck: ignore function-identifiers-in-lower-snake-case
    OtherName() = 2 # juliacheck: ignore do-not-set-variables-to-nan
    # juliacheck: ignore do-not-set-variables-to-nan
    ThirdName() = NaN
    # juliacheck: ignore function-identifiers-in-lower-snake-case
    function FourthName()

        return x = NaN
    end
    """
    checks = Analysis.Check[
        Analysis.FunctionIdentifiersInLowerSnakeCase.Check(),
        Analysis.DoNotSetVariablesToNan.Check(),
    ]
    violations = Analysis.run_analysis(SourceFile(code), checks)
    reported = sort([(v.linepos[1], Analysis.id(v.check)) for v in violations])

    @test reported == [
        (2, "function-identifiers-in-lower-snake-case"),
        (4, "function-identifiers-in-lower-snake-case"),
        (8, "do-not-set-variables-to-nan"),
    ]
end
