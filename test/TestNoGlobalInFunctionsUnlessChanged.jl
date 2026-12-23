#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files, and runs the rule next to `avoid-global-variables` and
`do-not-create-global-variables-in-functions`: the three rules are complementary, so a
global in a function is reported by one of them and not by two.
=#
@testitem "NoGlobalInFunctionsUnlessChanged.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis: AvoidGlobalVariables, DoNotCreateGlobalVariablesInFunctions,
        NoGlobalInFunctionsUnlessChanged

    function violations(check, text)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.AbstractCheck[check])
    end
    unneeded(text) = violations(NoGlobalInFunctionsUnlessChanged.Check(), text)
    avoiding(text) = violations(AvoidGlobalVariables.Check(), text)
    creating(text) = violations(DoNotCreateGlobalVariablesInFunctions.Check(), text)
    "The text each violation covers, sliced from the bytes of the source."
    function covered(violations)
        return [String(codeunits(v.sourcefile.code)[v.bufferrange]) for v in violations]
    end
    "The lines of the violations."
    lines(violations) = [v.linepos[1] for v in violations]
    "The byte ranges of the violations."
    ranges(violations) = [v.bufferrange for v in violations]

    # The code of a function `f`, in a module that has the globals `OLD` and `OTHER`.
    in_module(body) = "module M\nOLD = 0\nOTHER = 0\nfunction f()\n$body\nend\nend\n"
    # The lines of the function body are 5 on, the line of the function is 4.
    body_line = 5

    @testset "the example of the rule" begin
        bad = """
        module MyModule
            MY_GLOBAL_VAR::Int64 = 42

            function read_access()::Nothing
                global MY_GLOBAL_VAR
                # The line above announces the intent to change MY_GLOBAL_VAR, ...
                # ...but no such change is implemented.
                println("MY_GLOBAL_VAR equals ", MY_GLOBAL_VAR)
                return nothing
            end
        end # module MyModule
        """
        found = unneeded(bad)
        @test covered(found) == ["MY_GLOBAL_VAR"]
        @test [v.linepos for v in found] == [(5, 16)]
        @test occursin("'MY_GLOBAL_VAR' is declared in a function that does not assign it",
                       only(found).msg)
        # The other rules leave the declaration out, and report the variable at the module level.
        @test lines(avoiding(bad)) == [2]
        @test isempty(creating(bad))

        good = """
        module MyModule
            MY_GLOBAL_VAR::Int64 = 42

            function read_access()::Nothing
                # Global is not used in this function; read access only.
                println("MY_GLOBAL_VAR equals ", MY_GLOBAL_VAR)
                return nothing
            end

            function write_access()::Nothing
                global MY_GLOBAL_VAR
                # Julia requires the global keyword here to change the variable
                MY_GLOBAL_VAR = 888
                return nothing
            end
        end # module MyModule
        """
        @test isempty(unneeded(good))
        # The variable, and the function that changes it, are left to the other rule.
        @test lines(avoiding(good)) == [2, 11]
    end

    # What each rule reports for the code of a function, as the table of the discussion.
    @testset "needed or not: $name" for (name, body, unneeds, avoids, creates) in [
        ("a read", "global OLD\nprintln(OLD)", ["OLD"], [], []),
        ("an assignment", "global OLD\nOLD = 1", [], ["OLD"], []),
        ("an operator in the statement", "global OLD += 1", [], ["OLD"], []),
        ("an operator in the statement, a name that the module does not have", "global NEW += 1",
         [], ["NEW"], []),
        ("an operator", "global OLD\nOLD += 1", [], ["OLD"], []),
        ("an element", "global OLD\nOLD[1] = 1", ["OLD"], [], []),
        ("a field", "global OLD\nOLD.field = 1", ["OLD"], [], []),
        ("an update in place", "global OLD\nOLD .= 1", ["OLD"], [], []),
        ("a call that changes what it holds", "global OLD\npush!(OLD, 1)", ["OLD"], [], []),
        ("two names, the second assigned", "global OLD, OTHER\nOTHER = 1", ["OLD"], ["OTHER"], []),
        ("two names, the first assigned", "global OLD, OTHER\nOLD = 1", ["OTHER"], ["OLD"], []),
        ("two names, none assigned", "global OLD, OTHER\nprintln(OLD, OTHER)",
         ["OLD", "OTHER"], [], []),
        ("two statements", "global OLD\nglobal OTHER\nOTHER = 1", ["OLD"], ["OTHER"], []),
        ("an assignment in a function in it", "global OLD\ng() = (OLD = 1)", [], ["OLD"], []),
        ("an assignment in a do block", "global OLD\nforeach(1:2) do i\nOLD = i\nend",
         [], ["OLD"], []),
        ("a macro call that may assign", "global OLD\n@change OLD.field = 1", [], ["OLD"], []),
        ("an assignment in a quote", "global OLD\ng() = quote OLD = 1 end", ["OLD"], [], []),
        ("an assignment in @eval", "global OLD\n@eval OLD = 1", ["OLD"], [], []),
        ("an assignment that is interpolated", "global OLD\ne = quote \$(OLD = 1) end",
         [], ["OLD"], []),
        ("a name that the module does not have", "global NEW\nprintln(NEW)", [], ["NEW"], []),
        ("a name that the module does not have, assigned", "global NEW\nNEW = 1", [], ["NEW"], []),
        ("the assignment is in the statement", "global OLD = 1", [], ["OLD"], []),
        ("a creation", "global NEW = 1", [], [], ["NEW"]),
        ("a typed creation", "global NEW::Int = 1", [], [], ["NEW"]),
        ("a creation and a change", "global OLD, NEW = 1, 2", [], ["OLD"], ["NEW"]),
        ("a constant", "global const CONSTANT = 1", [], [], []),
    ]
        text = in_module(body)
        @test covered(unneeded(text)) == unneeds
        # Everything but the globals at module level, which only the other rule reports.
        function_level = filter(v -> v.linepos[1] >= body_line, avoiding(text))
        @test covered(function_level) == avoids
        @test covered(creating(text)) == creates
        # The rules never report the same global.
        reported = [ranges(unneeded(text)), ranges(function_level), ranges(creating(text))]
        @test length(unique(vcat(reported...))) == length(vcat(reported...))
    end

    @testset "the same variable in two functions is judged in each" begin
        text = """
        module M
        OLD = 0
        function reads()
            global OLD
            return OLD
        end
        function assigns()
            global OLD
            OLD = 1
        end
        function reads_again()
            global OLD
            return OLD + 1
        end
        end
        """
        @test lines(unneeded(text)) == [4, 12]
        @test lines(filter(v -> v.linepos[1] > 2, avoiding(text))) == [8]
    end

    @testset "every form of function" begin
        for (form, code) in [
            "long form" => "function f()\n global OLD\n println(OLD)\nend",
            "short form" => "f() = (global OLD; OLD)",
            "anonymous function" => "f = () -> (global OLD; OLD)",
            "anonymous function, long form" => "f = function ()\n global OLD\n OLD\nend",
            "arrow with a block" => "f = x -> begin\n global OLD\n OLD + x\nend",
            "do block" => "foreach(1:2) do i\n global OLD\n println(OLD + i)\nend",
            "nested function" => "function f()\n function g()\n global OLD\n OLD\n end\nend",
            "macro" => "macro m()\n global OLD\n OLD\nend",
            "conditional" => "function f(ok)\n if ok\n global OLD\n end\n OLD\nend",
        ]
            @testset "$form" begin
                text = "module M\nOLD = 0\n$code\nend\n"
                @test covered(unneeded(text)) == ["OLD"]
                @test "OLD" ∉ covered(filter(v -> v.linepos[1] > 2, avoiding(text)))
            end
        end
    end

    @testset "what is not in a function" begin
        for (where_, code) in [
            "module level" => "global OLD",
            "loop" => "for i in 1:2\n global OLD\nend",
            "if" => "if true\n global OLD\nend",
            "macro call" => "@testset \"t\" begin\n global OLD\nend",
            "let" => "let\n global OLD\nend",
        ]
            @testset "$where_" begin
                @test isempty(unneeded("module M\nOLD = 0\n$code\nend\n"))
            end
        end
    end

    @testset "quoted code is a template that does not run" begin
        quoted = "module M\nOLD = 0\nquote\n function f()\n  global OLD\n end\nend\nend\n"
        @test isempty(unneeded(quoted))
        @test isempty(unneeded("module M\nOLD = 0\n@eval function f()\n global OLD\nend\nend\n"))
    end

    @testset "the range is the name, in bytes" begin
        text = "ωx = 0\nωy = 0\nfunction f()\n    global ωx, ωy\n    println(ωx)\nend\n"
        found = unneeded(text)
        @test covered(found) == ["ωx", "ωy"]
        @test [v.linepos for v in found] == [(4, 12), (4, 16)]
        # `ω` takes two bytes: 8 bytes in each of the first two lines, 13 in the third, and
        # 4 spaces and `global ` come before the first name.
        @test ranges(found) == [41:43, 46:48]
    end

    @testset "each declaration is reported by one rule" begin
        # Code with every kind of statement: a name is reported by one rule at most.
        text = """
        module Everything
        EXISTING = 1
        OTHER = 2
        const CONSTANT = Ref(3)
        function creates_and_changes()
            global EXISTING = 3
            global NEW_ONE = 4
            global EXISTING, NEW_TWO = 5, 6
            global DECLARED
            return nothing
        end
        function does_not_assign()
            global OTHER
            global CONSTANT
            CONSTANT[] += 1
            return nothing
        end
        function assigns_one()
            global EXISTING, OTHER
            OTHER = 7
            return nothing
        end
        end
        """
        found = unneeded(text)
        avoids = avoiding(text)
        creates = creating(text)
        @test lines(found) == [13, 14, 19]
        @test covered(found) == ["OTHER", "CONSTANT", "EXISTING"]
        @test lines(creates) == [7, 8]
        @test covered(creates) == ["NEW_ONE", "NEW_TWO"]
        # The two globals at the module level, the two statements that change a variable of
        # the module, the declaration of a name that is unseen, and `OTHER`, which the last
        # function assigns while `EXISTING`, in the same statement, is left to the new rule.
        @test lines(avoids) == [2, 3, 6, 8, 9, 19]
        @test covered(filter(v -> v.linepos[1] == 19, avoids)) == ["OTHER"]
        @test length(unique(vcat(ranges(found), ranges(avoids), ranges(creates)))) ==
              length(found) + length(avoids) + length(creates)
    end
end
