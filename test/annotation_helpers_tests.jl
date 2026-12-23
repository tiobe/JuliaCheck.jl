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

    a = Set(["rule-a"])

    code = "# juliacheck: ignore rule-a\nx = 1\ny = 2\n"
    @test silenced_rules(code) == Dict(1 => a, 2 => a)
    # Blank lines and comments are covered too, also a block comment.
    code = "# juliacheck: ignore rule-a\n\n# why\n#=\nmore\n=#\n    x = 1\ny = 2\n"
    @test silenced_rules(code) == Dict(line => a for line in 1:7)
    # Two annotations for one line.
    code = """
    # juliacheck: ignore rule-a
    # juliacheck: ignore rule-b
    x = 1 # juliacheck: ignore rule-c
    """
    @test silenced_rules(code)[3] == Set(["rule-a", "rule-b", "rule-c"])
    # No code follows: the comments down to the end of the file are covered.
    code = "x = 1\n# juliacheck: ignore rule-a\n# note"
    @test silenced_rules(code) == Dict(2 => a, 3 => a)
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
    checks = Analysis.AbstractCheck[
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

@testitem "Reports on comment lines can be silenced" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    code = """
    # juliacheck: ignore line-length-limit
    # $("long " ^ 20)
    x = 1
    # $("long " ^ 20)
    """
    checks = Analysis.AbstractCheck[Analysis.LineLengthLimit.Check()]
    violations = Analysis.run_analysis(SourceFile(code), checks)

    @test [v.linepos[1] for v in violations] == [4]
end

@testitem "Problems of annotations" begin
    using JuliaCheck.AnnotationHelpers: annotation_problems

    known = ["line-length-limit", "use-american-english"]
    problems(code) = annotation_problems(code, known)
    malformed = "Expected `juliacheck: ignore rule-id ...` on one line."

    @test isempty(problems("# juliacheck: ignore line-length-limit -- a long URL\n"))
    @test isempty(problems("x = \"# juliacheck: off\"\n# about juliacheck: nothing\n"))
    @test problems("x = 1\n# juliacheck: off\n") == [2 => malformed]
    @test problems("# juliacheck: ignore\n") == [1 => malformed]
    @test problems("# juliacheck: ignore -- why\n") == [1 => malformed]
    @test problems("#= juliacheck: ignore\nline-length-limit =#\n") == [1 => malformed]

    code = "# juliacheck: ignore line-lenght-limit, use-american-english\n"
    @test problems(code) ==
        [1 => "Unknown rule `line-lenght-limit,`. Did you mean `line-length-limit`?"]
    code = "# juliacheck: ignore use-american-english because\n"
    @test problems(code) == [1 => "Unknown rule `because`. A reason starts with `--`."]
end

@testitem "Annotations of a file are warned about" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    checks = Analysis.AbstractCheck[Analysis.LineLengthLimit.Check()]
    run(code) = Analysis.run_analysis(SourceFile(code; filename="a.jl"), checks)

    # A rule that does not run is known.
    @test_logs run("x = 1 # juliacheck: ignore use-american-english\n")
    message = "a.jl:1: Unknown rule `no-such-thing`. A reason starts with `--`."
    @test_logs (:warn, message) run("x = 1 # juliacheck: ignore no-such-thing\n")
end
