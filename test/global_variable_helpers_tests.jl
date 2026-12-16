@testitem "Global variable helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, children, kind, @K_str
    using .JuliaCheck.GlobalVariableHelpers: created_globals, global_assignees,
        is_inside_function, module_level_names
    using .JuliaCheck.SyntaxNodeHelpers: find_descendants

    make_node(input::String)::SyntaxNode = parseall(SyntaxNode, input)
    "The `global` statements of the code, in source order."
    global_statements(code::String) = find_descendants(n -> kind(n) == K"global", make_node(code))
    "The names that each `global` statement of the code creates, in source order."
    created(code::String) = [string.(created_globals(s)) for s in global_statements(code)]
    "The names that each `global` statement of the code gives a value to."
    assigned(code::String) = [string.(global_assignees(s)) for s in global_statements(code)]
    "The names at the level of the first module of the code, or of the file if there is none."
    function names(code::String)
        root = make_node(code)
        modules = find_descendants(n -> kind(n) == K"module", root)
        return module_level_names(isempty(modules) ? root : first(modules))
    end

    @testset "global_assignees: what a statement gives a value to" begin
        @test assigned("global X = 1") == [["X"]]
        @test assigned("global X::Int = 1") == [["X"]]
        @test assigned("global A, B = 1, 2") == [["A", "B"]]
        @test assigned("global (A, B) = (1, 2)") == [["A", "B"]]
        @test assigned("global A, B::Int = 1, 2") == [["A", "B"]]
        @test assigned("global first, rest... = 1, 2, 3") == [["first", "rest"]]
        # Only the outer assignment: `b` is not declared global, so it is a local variable.
        @test assigned("global a = b = 1") == [["a"]]
        @test assigned("global a, b = c = (1, 2)") == [["a", "b"]]
        # A `global` inside the assignment is a statement of its own, with its own names.
        @test assigned("global a = global b = 1") == [["a"], ["b"]]
        # Julia rejects this form, and JuliaSyntax reads it as `x = ((1, y) = 2)`: only the
        # outer name is known, and the test keeps it that way if the syntax tree changes.
        @test assigned("global x = 1, y = 2") == [["x"]]
        # No value, an operator, a field or an element, a constant, a name that is computed.
        @test assigned("global X") == [String[]]
        @test assigned("global A, B") == [String[]]
        @test assigned("global X += 1") == [String[]]
        @test assigned("global X.y = 1") == [String[]]
        @test assigned("global X[1] = 1") == [String[]]
        @test assigned("global A, X.y = 1, 2") == [["A"]]
        @test assigned("global const X = 1") == [String[]]
        @test assigned("const global X = 1") == [String[]]
    end

    @testset "is_inside_function" begin
        inside(code) = [is_inside_function(s) for s in global_statements(code)]
        @test inside("function f()\n global X = 1\nend") == [true]
        @test inside("f() = (global X = 1)") == [true]
        @test inside("f = () -> (global X = 1)") == [true]
        @test inside("f = function ()\n global X = 1\nend") == [true]
        @test inside("foreach(1:2) do i\n global X = i\nend") == [true]
        @test inside("macro m()\n global X = 1\nend") == [true]
        @test inside("function f()\n g() = (global X = 1)\nend") == [true]
        @test inside("global X = 1") == [false]
        @test inside("module M\nglobal X = 1\nend") == [false]
        @test inside("for i in 1:2\n global X = i\nend") == [false]
        @test inside("@testset \"t\" begin\n global X = 1\nend") == [false]
        @test inside("if true\n global X = 1\nend") == [false]
    end

    @testset "created_globals: a name that the module does not have" begin
        @test created("module M\nfunction f()\n global NEW = 1\nend\nend") == [["NEW"]]
        @test created("module M\nNEW = 0\nfunction f()\n global NEW = 1\nend\nend") == [String[]]
        @test created("module M\nfunction f()\n global A, B = 1, 2\nend\nend") == [["A", "B"]]
        @test created("module M\nA = 0\nfunction f()\n global A, B = 1, 2\nend\nend") == [["B"]]
        @test created("module M\nB = 0\nfunction f()\n global A, B = 1, 2\nend\nend") == [["A"]]
        @test created("module M\nfunction f()\n global X::Int = 1\nend\nend") == [["X"]]
        # A chained assignment creates its first name only, the other is a local variable.
        @test created("module M\nfunction f()\n global A = b = 1\nend\nend") == [["A"]]
        # A nested `global` is a statement of its own, so each one is judged on its own.
        nested = "function f()\n global A = global B = 1\nend"
        @test created("module M\n$nested\nend") == [["A"], ["B"]]
        @test created("module M\nB = 0\n$nested\nend") == [["A"], String[]]
    end

    @testset "created_globals: nothing is created" begin
        # Not in a function, no value, an operator, a field, an element, a constant.
        @test created("module M\nglobal X = 1\nend") == [String[]]
        @test created("module M\nfunction f()\n global X\nend\nend") == [String[]]
        @test created("module M\nfunction f()\n global X += 1\nend\nend") == [String[]]
        @test created("module M\nfunction f()\n global X.y = 1\nend\nend") == [String[]]
        @test created("module M\nfunction f()\n global X[1] = 1\nend\nend") == [String[]]
        @test created("module M\nfunction f()\n global const X = 1\nend\nend") == [String[]]
        @test created("module M\nfunction f()\n const global X = 1\nend\nend") == [String[]]
    end

    @testset "created_globals: every function creates a name that is new" begin
        code = "module M\nfunction f()\n global TWICE = 1\nend\ng() = (global TWICE = 2)\nend"
        @test created(code) == [["TWICE"], ["TWICE"]]
        # Another global statement in a function does not make the name known.
        @test created("module M\nfunction f()\n global X = 1\n global X = 2\nend\nend") ==
            [["X"], ["X"]]
    end

    @testset "created_globals: the module that the statement is in" begin
        # A name of another module, or of an enclosing one, is not the name of the module.
        @test created("module M\nfunction f()\n global G = 1\nend\nend\nmodule N\nG = 1\nend") ==
            [["G"]]
        @test created("module M\nG = 1\nmodule N\nfunction f()\n global G = 1\nend\nend\nend") ==
            [["G"]]
        @test created("module M\nmodule N\nG = 1\nfunction f()\n global G = 1\nend\nend\nend") ==
            [String[]]
        # A bare module, and a file without a module, whose root is the module.
        @test created("baremodule M\nfunction f()\n global G = 1\nend\nend") == [["G"]]
        @test created("function f()\n global G = 1\nend") == [["G"]]
        @test created("G = 0\nfunction f()\n global G = 1\nend") == [String[]]
    end

    @testset "created_globals: anonymous functions and do blocks" begin
        @test created("module M\ng = () -> (global L = 1)\nend") == [["L"]]
        @test created("module M\nfoo(1) do x\n global D = x\nend\nend") == [["D"]]
        @test created("module M\nL = 0\ng = () -> (global L = 1)\nend") == [String[]]
    end

    @testset "module_level_names: assignments and declarations" begin
        @test names("module M\nA = 1\nB::Int = 2\nC::Int\nD, E = 1, 2\nend") ==
            Set(["A", "B", "C", "D", "E"])
        @test names("module M\nconst K = 1\nglobal G = 1\nglobal H\nconst global I = 1\nend") ==
            Set(["K", "G", "H", "I"])
        @test names("module M\nA = B = 1\nend") == Set(["A", "B"])
        # A field or an element is not a variable, and a keyword argument is not an assignment.
        @test isempty(names("module M\nA.b = 1\nC[1] = 2\nf(d = 3)\nend"))
        # An assignment in an `if` and in a loop counts.
        @test names("module M\nif true\n A = 1\nend\nfor i in 1:2\n B = i\nend\nend") ==
            Set(["A", "B"])
    end

    @testset "module_level_names: definitions" begin
        code = """
        module M
        function f(x) x end
        g(x) = x
        macro m() end
        struct S
            field::Int
        end
        mutable struct T <: Any end
        struct P{X} end
        abstract type A end
        abstract type B <: A end
        primitive type Prim 8 end
        module N
            inner = 1
        end
        end
        """
        @test names(code) == Set(["f", "g", "m", "S", "T", "P", "A", "B", "Prim", "N"])
        # The names of the arguments and what a function assigns are not in the module.
        @test names("module M\nfunction f(x)\n local_name = x\nend\nend") == Set(["f"])
        @test names("module M\nh = x -> (inner = x)\nend") == Set(["h"])
        @test isempty(names("module M\nforeach(1:2) do i\n inner = i\nend\nend"))
    end

    @testset "module_level_names: imports and macro calls" begin
        @test names("module M\nusing A: x, y\nimport B\nimport C: z as w\nend") ==
            Set(["A", "x", "y", "B", "C", "z", "w"])
        # Each identifier in a macro call may be a name that it defines.
        @test issubset(Set(["Color", "red", "green"]), names("module M\n@enum Color red green\nend"))
        @test "Point" in names("module M\nBase.@kwdef struct Point\n x::Int\nend\nend")
        # The body of a function in a macro call is not at the level of the module.
        code = "module M\n@testset \"t\" begin\n function f()\n  inner = 1\n end\nend\nend"
        @test "f" in names(code)
        @test "inner" ∉ names(code)
    end

    @testset "module_level_names: the file when there is no module" begin
        @test names("A = 1\nfunction f() end") == Set(["A", "f"])
        # A module is a name in the file, and what it has is not.
        root_names = module_level_names(make_node("module M\ninner = 1\nend\nA = 1"))
        @test root_names == Set(["M", "A"])
    end
end
