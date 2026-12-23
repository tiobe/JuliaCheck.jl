#=
This test is separate from the goldenfile tests because it uses in-code strings as input
instead of files, and runs the rule next to `avoid-global-variables`: the two rules are
complementary, so a global is reported by one of them and not by both.
=#
@testitem "DoNotCreateGlobalVariablesInFunctions.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis: AvoidGlobalVariables, DoNotCreateGlobalVariablesInFunctions

    function violations(check, text)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.AbstractCheck[check])
    end
    creating(text) = violations(DoNotCreateGlobalVariablesInFunctions.Check(), text)
    avoiding(text) = violations(AvoidGlobalVariables.Check(), text)
    "The text each violation covers, sliced from the bytes of the source."
    function covered(violations)
        return [String(codeunits(v.sourcefile.code)[v.bufferrange]) for v in violations]
    end
    "The lines of the violations."
    lines(violations) = [v.linepos[1] for v in violations]

    # The code of a function `f` that has a global at module level called `OLD`.
    in_module(body) = "module M\nOLD = 0\nfunction f()\n$body\nend\nend\n"
    # The lines of the function body are 4 on, the line of the function is 3.
    body_line = 4

    @testset "the example of the rule" begin
        bad = """
        module MyModule
            function create_global_var()::Nothing
                global MY_GLOBAL_VAR::Int64 = 42 # Do not create global variables in functions
                return nothing
            end
        end # module MyModule
        """
        found = creating(bad)
        @test covered(found) == ["MY_GLOBAL_VAR"]
        @test [v.linepos for v in found] == [(3, 16)]
        @test occursin("'MY_GLOBAL_VAR' is created in a function", only(found).msg)
        # The other rule leaves it out.
        @test isempty(avoiding(bad))

        good = """
        module MyModule
            MY_GLOBAL_VAR::Int64 = 42 # Only create global variables on module level

            function update_global_var()::Nothing
                global MY_GLOBAL_VAR = 43
                return nothing
            end
        end # module MyModule
        """
        @test isempty(creating(good))
        # The module level and the change are both reported by the other rule.
        @test lines(avoiding(good)) == [2, 5]
    end

    # The table that the ticket discusses: what each rule reports for the code of a function.
    @testset "creation or change: $name" for (name, body, creates, avoids) in [
        ("a new name", "global NEW = 1", ["NEW"], []),
        ("an existing name", "global OLD = 2", [], ["OLD"]),
        ("a declaration, then an assignment", "global OLD\nOLD = 3", [], ["OLD"]),
        ("a declaration of a new name", "global ONLY_DECLARED", [], ["ONLY_DECLARED"]),
        ("two new names", "global A, B = 1, 2", ["A", "B"], []),
        ("an existing name and a new one", "global OLD, B = 1, 2", ["B"], ["OLD"]),
        ("a new name and an existing one", "global A, OLD = 1, 2", ["A"], ["OLD"]),
        ("a typed new name", "global TYPED::Int = 1", ["TYPED"], []),
        ("a constant", "global const CONSTANT = 1", [], []),
        ("a constant, the other way round", "const global CONSTANT = 1", [], []),
        ("a change by an operator", "global OLD += 1", [], ["OLD"]),
        ("a field", "global OLD.field = 1", [], ["OLD"]),
        ("an element", "global OLD[1] = 1", [], ["OLD"]),
        # Only the first name of a chain is global, the other is local to the function.
        ("a chain of assignments", "global A = b = 1", ["A"], []),
        ("a chain with an existing name", "global A = OLD = 1", ["A"], []),
        ("a chain after a tuple", "global A, B = c = (1, 2)", ["A", "B"], []),
        # The inner `global` is a statement of its own.
        ("a global in a global", "global A = global B = 1", ["A", "B"], []),
        ("a global in a global, one existing", "global A = global OLD = 1", ["A"], ["OLD"]),
        # Julia rejects this form, `x = ((1, y) = 2)`: only the first name is known.
        ("an assignment that Julia rejects", "global A = 1, b = 2", ["A"], []),
    ]
        text = in_module(body)
        @test covered(creating(text)) == creates
        # Everything but the global at module level, which only the other rule reports.
        function_level = filter(v -> v.linepos[1] >= body_line, avoiding(text))
        @test covered(function_level) == avoids
        # The rules never report the same global.
        @test isdisjoint([v.bufferrange for v in creating(text)],
                         [v.bufferrange for v in avoiding(text)])
    end

    @testset "the same new name in two functions is reported in each" begin
        text = "module M\nfunction f()\n global TWICE = 1\nend\ng() = (global TWICE = 2)\nend\n"
        @test covered(creating(text)) == ["TWICE", "TWICE"]
        @test lines(creating(text)) == [3, 5]
        @test isempty(avoiding(text))
    end

    @testset "every form of function" begin
        for (form, code) in [
            "long form" => "function f()\n global X = 1\nend",
            "short form" => "f() = (global X = 1)",
            "anonymous function" => "f = () -> (global X = 1)",
            "anonymous function, long form" => "f = function ()\n global X = 1\nend",
            "arrow with a block" => "f = x -> begin\n global X = x\nend",
            "do block" => "foreach(1:2) do i\n global X = i\nend",
            "nested function" => "function f()\n g() = (global X = 1)\nend",
            "macro" => "macro m()\n global X = 1\nend",
            "inner constructor" => "struct S\n S() = (global X = 1; new())\nend",
            "method of a callable object" => "(s::S)(x) = (global X = x)",
            "short-circuit" => "function f(ok)\n ok && (global X = 1)\nend",
            "conditional" => "function f(ok)\n if ok\n global X = 1\n end\nend",
            "loop in a function" => "function f()\n for i in 1:2\n global X = i\n end\nend",
            "try block" => "function f()\n try\n global X = 1\n catch\n end\nend",
        ]
            @testset "$form" begin
                @test covered(creating("module M\n$code\nend\n")) == ["X"]
                # The function may be assigned to a global, which the other rule reports.
                @test "X" ∉ covered(avoiding("module M\n$code\nend\n"))
            end
        end
    end

    @testset "what is not in a function" begin
        for (where_, code) in [
            "module level" => "global X = 1",
            "loop" => "for i in 1:2\n global X = i\nend",
            "begin block" => "begin\n global X = 1\nend",
            "if" => "if true\n global X = 1\nend",
            "macro call" => "@testset \"t\" begin\n global X = 1\nend",
            "let" => "let\n global X = 1\nend",
        ]
            @testset "$where_" begin
                @test isempty(creating("module M\n$code\nend\n"))
                # Where the global is, in a function or not, does not change what the other
                # rule does for a global that is at the module level.
                @test !isempty(avoiding("module M\n$code\nend\n"))
            end
        end
    end

    @testset "a name that the module has" begin
        @testset "$what" for (what, definition) in [
            "assignment" => "X = 0",
            "typed assignment" => "X::Int = 0",
            "typed declaration" => "X::Int",
            "tuple" => "X, Y = 1, 2",
            "constant" => "const X = 0",
            "global at module level" => "global X = 0",
            "bare global" => "global X",
            "function" => "function X() end",
            "short function" => "X() = 1",
            "macro" => "macro X() end",
            "struct" => "struct X end",
            "mutable struct with a supertype" => "mutable struct X <: Any end",
            "parametric struct" => "struct X{T} end",
            "abstract type" => "abstract type X end",
            "primitive type" => "primitive type X 8 end",
            "module" => "module X end",
            "import" => "import A: X",
            "import as" => "import A: Y as X",
            "using" => "using A: X",
            "a name given to a macro" => "@enum Color X Y",
            "assignment in an if" => "if true\n X = 1\nend",
        ]
            text = "module M\n$definition\nfunction f()\n global X = 1\nend\nend\n"
            @test isempty(creating(text))
        end

        @testset "$what" for (what, definition) in [
            "a field of a struct" => "struct S\n X::Int\nend",
            "a local of another function" => "function g()\n X = 1\nend",
            "a parameter of another function" => "function g(X) end",
            "the body of a do block" => "foreach(1:2) do i\n X = i\nend",
            "a keyword argument" => "g(X = 1)",
            "an element" => "X[1] = 1",
            "a field assignment" => "X.field = 1",
        ]
            text = "module M\n$definition\nfunction f()\n global X = 1\nend\nend\n"
            @test covered(creating(text)) == ["X"]
        end
    end

    @testset "the module that the global belongs to" begin
        # Names of another module are not names of this one.
        text = "module M\nG = 1\nmodule N\nfunction f()\n global G = 1\nend\nend\nend\n"
        @test covered(creating(text)) == ["G"]
        text = "module M\nmodule N\nG = 1\nfunction f()\n global G = 1\nend\nend\nend\n"
        @test isempty(creating(text))
        # A file without a module, where the file is the module.
        @test covered(creating("function f()\n global X = 1\nend\n")) == ["X"]
        @test isempty(creating("X = 0\nfunction f()\n global X = 1\nend\n"))
        # The order does not matter: the name is at the level of the module after the function.
        @test isempty(creating("function f()\n global X = 1\nend\nX = 0\n"))
    end

    @testset "a global that is a statement of a function that is not run" begin
        # Code in quote and in @eval is a template: the rule does not look into it.
        @test isempty(creating("module M\nquote\n function f()\n  global X = 1\n end\nend\nend\n"))
        @test isempty(creating("module M\n@eval function f()\n global X = 1\nend\nend\n"))
    end

    @testset "the range is the name, in bytes" begin
        text = "ωω = 0\nfunction f()\n    global ωx::Int, ωy = 1, 2\nend\n"
        found = creating(text)
        @test covered(found) == ["ωx", "ωy"]
        @test [v.linepos for v in found] == [(3, 12), (3, 21)]
        # `ω` takes two bytes: the first line has 9 bytes, the second 13, and 4 spaces and
        # `global ` come before the first name.
        @test [v.bufferrange for v in found] == [34:36, 44:46]
        # The name of a global of a typed variable and the type are not confused.
        @test covered(creating("function f()\n global v::Vector{Int} = []\nend\n")) == ["v"]
    end

    @testset "each global is reported by one rule" begin
        # Code with every kind of statement: the rules report the `global` statements that are
        # not constants and have a name, each of them once, and never at the same name.
        text = """
        module Everything
        EXISTING = 1
        const CONSTANT = 2
        function f()
            global EXISTING = 3
            global NEW_ONE = 4
            global EXISTING, NEW_TWO = 5, 6
            global DECLARED
            global const CONST_NEW = 7
            return nothing
        end
        end
        """
        creates = creating(text)
        avoids = avoiding(text)
        @test covered(creates) == ["NEW_ONE", "NEW_TWO"]
        @test lines(creates) == [6, 7]
        # `EXISTING` at the module level, and the three statements that only change or declare.
        @test lines(avoids) == [2, 5, 7, 8]
        @test isdisjoint([v.bufferrange for v in creates], [v.bufferrange for v in avoids])
    end
end
