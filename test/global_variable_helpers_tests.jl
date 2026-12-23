@testitem "Global variable helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, children, kind, @K_str
    using .JuliaCheck.GlobalVariableHelpers: created_globals, declared_globals,
        global_assignees, is_inside_function, module_level_names, unneeded_globals
    using .JuliaCheck.SyntaxNodeHelpers: find_descendants

    make_node(input::String)::SyntaxNode = parseall(SyntaxNode, input)
    "The `global` statements of the code, in source order."
    global_statements(code::String) = find_descendants(n -> kind(n) == K"global", make_node(code))
    "The names that each `global` statement of the code creates, in source order."
    created(code::String) = [string.(created_globals(s)) for s in global_statements(code)]
    "The names that each `global` statement of the code gives a value to."
    assigned(code::String) = [string.(global_assignees(s)) for s in global_statements(code)]
    "The names that each `global` statement of the code names, with a value or without."
    declared(code::String) = [string.(declared_globals(s)) for s in global_statements(code)]
    "The names that each `global` statement of the code declares and does not need."
    unneeded(code::String) = [string.(unneeded_globals(s)) for s in global_statements(code)]
    "A function with `body`, in a module that has `X`, `Y` and `K`, a `const` that holds a `Ref`."
    function in_function(body::String)::String
        return "module M\nX = 0\nY = 0\nconst K = Ref(0)\nfunction f()\n$body\nend\nend"
    end
    "The names that the one `global` statement of a function with `body` does not need."
    unneeded_in(body::String) = only(unneeded(in_function(body)))
    "The names that each `global` statement of a function with `body` does not need."
    unneeded_each(body::String) = unneeded(in_function(body))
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
        @test assigned("global (; a, b::Int) = values") == [["a", "b"]]
        @test created(in_function("global (; a, X) = values")) == [["a"]]
        # An assignment by name changes a variable that is declared.
        @test unneeded_in("global X, Y\n(; X, Y) = values") == String[]
        @test names("(; a, b) = values") == Set(["a", "b"])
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

    @testset "module_level_names: the macro @. is read as its dots" begin
        # Another macro may define any name that it is given, `@.` only broadcasts, as `.=`.
        @test names("module M\nA .= B .+ C\nend") == Set(["A"])
        @test names("module M\n@. A = B + C\nend") == Set(["A"])
        @test names("module M\nBase.@. A = B + C\nend") == Set(["A"])
        @test isempty(names("module M\n@. A += 1\nend"))
        @test names("module M\n@views A = B + C\nend") == Set(["+", "A", "B", "C"])
    end

    @testset "module_level_names: a method of a callable object defines no name" begin
        # The type of the object, the variable that holds it and the `Type` of a constructor
        # method are not names that the module defines, as the method has none.
        @test isempty(names("module M\nfunction (::Foo)(x) x end\nend"))
        @test isempty(names("module M\n(Self::Foo)(x) = x\nend"))
        @test isempty(names("module M\n(::Type{T})(x::Foo) where {T<:Number} = T(1)\nend"))
        # A function defines its own name.
        @test names("module M\nfunction f(x) x end\nend") == Set(["f"])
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

    @testset "declared_globals: what a statement names" begin
        @test declared("global A") == [["A"]]
        @test declared("global A, B") == [["A", "B"]]
        @test declared("global A = 1") == [["A"]]
        @test declared("global A, B = 1, 2") == [["A", "B"]]
        @test declared("global A::Int = 1") == [["A"]]
        @test declared("global A = b = 1") == [["A"]]
        @test declared("global A = global B = 1") == [["A"], ["B"]]
        # What is not a variable, or is a constant, or is changed by an operator, is not named.
        @test declared("global A.b = 1") == [String[]]
        @test declared("global A[1] = 1") == [String[]]
        @test declared("global A += 1") == [String[]]
        @test declared("global const A = 1") == [String[]]
        @test declared("const global A = 1") == [String[]]
    end

    @testset "unneeded_globals: a declaration that the function does not use" begin
        # Reading is allowed without the keyword.
        @test unneeded_in("global X\nprintln(X)") == ["X"]
        @test unneeded_in("global X\nreturn X + 1") == ["X"]
        # A call with a keyword argument called `X` is not an assignment of `X`.
        @test unneeded_in("global X\nprintln(X; sep = 1)\ng(X = 2)") == ["X"]
        # A field of a named tuple is not an assignment either.
        @test unneeded_in("global X\nt = (X = 1, b = 2)\nt") == ["X"]
        # Changing what the variable holds does not assign it.
        @test unneeded_in("global X\nX[1] = 1") == ["X"]
        @test unneeded_in("global X\nX.field = 1") == ["X"]
        @test unneeded_in("global X\nX.a.b[1].c = 1") == ["X"]
        @test unneeded_in("global X\npush!(X, 1)") == ["X"]
        @test unneeded_in("global K\nK[] += 1") == ["K"]
        # Nor does an update in place: the variable is the same after it.
        @test unneeded_in("global X\nX .= 1") == ["X"]
        @test unneeded_in("global X\nX .+= 1") == ["X"]
        @test unneeded_in("global X\nX[1:2] .= 1") == ["X"]
        # A name that is only used in a macro call.
        @test unneeded_in("global X\n@show X") == ["X"]
        @test unneeded_in("global X\n@info \"x\" value = X") == ["X"]
        # A local variable with another name.
        @test unneeded_in("global X\nz = 1\nz += X") == ["X"]
        # Each name of a statement is judged on its own, in source order.
        @test unneeded_in("global X, Y\nY = 1") == ["X"]
        @test unneeded_in("global X, Y\nX = 1") == ["Y"]
        @test unneeded_in("global X, Y\nprintln(X, Y)") == ["X", "Y"]
        @test unneeded_in("global X, Y\nX, Y = 1, 2") == String[]
        # Two statements, with different names.
        @test unneeded_each("global X\nglobal Y\nY = 1") == [["X"], String[]]
    end

    @testset "unneeded_globals: what assigns the variable" begin
        for (what, body) in [
            "an assignment" => "X = 1",
            "an assignment with a type" => "X::Int = 1",
            "an assignment of a chain" => "Z = X = 1",
            "an operator" => "X += 1",
            "an operator, the other kinds" => "X *= 2",
            "a tuple" => "X, Z = 1, 2",
            "a tuple, the other name" => "Z, X = 1, 2",
            "a tuple in parentheses" => "(X, Z) = (1, 2)",
            "a tuple with a splat" => "Z, X... = 1, 2, 3",
            "a loop" => "for X in 1:3\nend",
            "a loop with `=`" => "for X = 1:3\nend",
            "a second loop variable" => "for i in 1:3, X in 1:3\nend",
            "a generator" => "Z = [X for X in 1:3]",
            "a catch" => "try\nerror(\"a\")\ncatch X\nend",
            "a local variable" => "local X",
            "a local variable with a value" => "local X = 1",
            "a function that is defined" => "function X()\nend",
            "a function that is defined, short form" => "X() = 1",
            "a function that is defined, with a type" => "X(a::Int)::Int = a",
            "a declaration of the type" => "X::Int",
            "an assignment in a condition" => "if true\nX = 1\nend",
            "an assignment in a loop" => "while false\nX = 1\nend",
            "an assignment in a nested function" => "g() = (X = 1)",
            "an assignment in a nested function, long form" => "function g()\nX = 1\nend",
            "an assignment in an anonymous function" => "g = () -> (X = 1)",
            "an assignment in a do block" => "foreach(1:2) do i\nX = i\nend",
            "an assignment in a let block" => "let\nX = 1\nend",
            "a global statement that assigns" => "global X = 1",
            "a global statement that assigns, typed" => "global X::Int = 1",
            "a global statement with an operator" => "global X += 1",
            "a global statement of a tuple" => "global X, Z = 1, 2",
            "an assignment before the declaration, as local" => "X = 1\nglobal X",
        ]
            # `global X` is declared, and `body` is in the same function. A `body` that has
            # a `global` statement of its own is a second statement: neither reports a name.
            @test all(isempty, unneeded_each("global X\n$body"))
        end
    end

    @testset "unneeded_globals: a macro call may assign anything it is given" begin
        for (what, body) in [
            "an assignment" => "@change X = 1",
            "an operator" => "@change X += 1",
            "a field" => "@change X.field = 1",
            "an element" => "@change X[1] = 1",
            "a field of an element" => "@change X[1].field = 1",
            "an update in place" => "@change X .= 1",
            "a call with parentheses" => "@change(X.field = 1)",
            "a macro call in a macro call" => "@outer @inner X.field = 1",
            "a block in a macro call" => "@change begin\nX.field = 1\nend",
            "a loop in a macro call" => "@change for i in 1:2\nX.field = i\nend",
        ]
            @test unneeded_in("global X\n$body") == String[]
        end
        # The name is read in the arguments, or only in a part that is not assigned.
        @test unneeded_in("global X\n@change Y = X") == ["X"]
        @test unneeded_in("global X\n@change Y.field = X") == ["X"]
        @test unneeded_in("global X\n@change Y[X] = 1") == ["X"]
    end

    @testset "unneeded_globals: the module has the name" begin
        function_with(global_statement) =
            "function f()\n $global_statement\n println(NAME)\nend"
        @test unneeded("module M\nNAME = 0\n$(function_with("global NAME"))\nend") == [["NAME"]]
        # The order does not matter.
        @test unneeded("module M\n$(function_with("global NAME"))\nNAME = 0\nend") == [["NAME"]]
        # A name that the module does not have is not reported.
        @test unneeded("module M\n$(function_with("global NAME"))\nend") == [String[]]
        # The name is in another module, or in a function, and not at the level of the module.
        other = "module A\nNAME = 0\nend\nmodule M\n$(function_with("global NAME"))\nend"
        @test unneeded(other) == [String[]]
        local_name = "module M\nfunction g()\nNAME = 0\nend\n$(function_with("global NAME"))\nend"
        @test unneeded(local_name) == [String[]]
        # The nested module is the one that counts, and the file if there is no module.
        nested = "module M\nNAME = 0\nmodule N\nNAME = 1\n$(function_with("global NAME"))\nend\nend"
        @test unneeded(nested) == [["NAME"]]
        @test unneeded("NAME = 0\n$(function_with("global NAME"))") == [["NAME"]]
        @test unneeded(function_with("global NAME")) == [String[]]
        # Every way that a module has a name is good enough.
        for definition in ["const NAME = 1", "NAME::Int = 1", "NAME::Int", "function NAME()\nend",
                           "NAME() = 1", "struct NAME\nend", "abstract type NAME end",
                           "import Other: NAME", "using Other: NAME", "@enum Color NAME other",
                           "global NAME", "global NAME = 1"]
            # The last statement is the one in the function: a definition may be a statement.
            code = "module M\n$definition\n$(function_with("global NAME"))\nend"
            @test last(unneeded(code)) == ["NAME"]
        end
    end

    @testset "unneeded_globals: the function" begin
        # A function that does not assign the variable is reported even if another does.
        @test unneeded_each("global X\nprintln(X)\nend\nfunction g()\nglobal X\nX = 1") ==
              [["X"], String[]]
        # Every form of function.
        for code in ["function f()\n global X\n println(X)\nend",
                     "f() = (global X; X)",
                     "f = () -> (global X; X)",
                     "f = x -> begin\n global X\n x + X\nend",
                     "f = function ()\n global X\n X\nend",
                     "foreach(1:2) do i\n global X\n println(X + i)\nend",
                     "macro m()\n global X\n X\nend",
                     "function f(ok)\n if ok\n global X\n end\n println(X)\nend",
                     "function f()\n for i in 1:2\n global X\n println(X)\n end\nend"]
            @test unneeded("module M\nX = 0\n$code\nend") == [["X"]]
        end
        # A function that is in another is judged with the whole of the outer one.
        outer(inner, before="", after="") =
            "module M\nX = 0\nfunction f()\n$before\n$inner\n$after\nend\nend"
        inner = "g() = (global X; X)"
        @test unneeded(outer(inner)) == [["X"]]
        @test unneeded(outer(inner, "X = 1")) == [String[]]
        @test unneeded(outer(inner, "", "X = 1")) == [String[]]
        @test unneeded(outer("function g()\nglobal X\nX\nend", "", "foreach(1:2) do i\nX = i\nend")) ==
              [String[]]
        # The outer function declares, and the one in it assigns.
        @test unneeded(outer("global X\ng() = (X = 1)")) == [String[]]
        @test unneeded(outer("global X\ng() = X")) == [["X"]]
    end

    @testset "unneeded_globals: nothing to report" begin
        # Not in a function.
        @test unneeded("module M\nX = 0\nglobal X\nend") == [String[]]
        @test unneeded("module M\nX = 0\nfor i in 1:2\nglobal X\nend\nend") == [String[]]
        @test unneeded("module M\nX = 0\n@testset \"t\" begin\nglobal X\nend\nend") == [String[]]
        @test unneeded("X = 0\nglobal X") == [String[]]
        # What is not a declaration of a name.
        @test unneeded("module M\nX = 0\nfunction f()\nglobal X = 1\nend\nend") == [String[]]
        @test unneeded("module M\nX = 0\nfunction f()\nglobal X.field = 1\nend\nend") == [String[]]
        @test unneeded("module M\nX = 0\nfunction f()\nglobal X[1] = 1\nend\nend") == [String[]]
        @test unneeded("module M\nX = 0\nfunction f()\nglobal const X = 1\nend\nend") == [String[]]
        @test unneeded("module M\nX = 0\nfunction f()\nconst global X = 1\nend\nend") == [String[]]
    end

    @testset "unneeded_globals: a template does not assign" begin
        # Code in a template does not run where it is written, and `@eval` assigns the
        # variable of the module without the statement.
        for (what, body) in [
            "a quote block" => "g() = quote X = 1 end",
            "a quote block with an operator" => "e = quote\n X += 1\n end",
            "a quote with a colon" => "e = :(X = 1)",
            "@eval" => "@eval X = 1",
            "@eval with a block" => "@eval begin\n X = 1\n end",
            "Core.eval of a quote" => "Core.eval(@__MODULE__, :(X = 1))",
            "a quote in a quote" => "quote\n quote X = 1 end\n end",
            "a quote that is interpolated" => "quote \$(quote X = 1 end) end",
        ]
            @test unneeded_in("global X\n$body") == ["X"]
        end
        # A real assignment next to a template still counts.
        @test unneeded_in("global X\ne = :(X = 1)\nX = 2") == String[]
        # What is interpolated in a template is run in the function.
        for (what, body) in [
            "a quote" => "e = quote \$(X = 1) end",
            "a quote with a colon" => "e = :(\$(X = 1))",
            "a quote with a block" => "e = quote \$(begin\n X = 1\n end) end",
            "a quote with an operator" => "e = quote \$(X += 1) end",
            "@eval" => "@eval Y = \$(X = 1)",
        ]
            @test unneeded_in("global X\n$body") == String[]
        end
        # The name of another variable in a template does not matter, nor does a template
        # that is not about the variable.
        @test unneeded_in("global X\ne = :(Y = 1)\nprintln(X)") == ["X"]
    end
end

@testitem "Constant helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, kind, sourcetext, @K_str
    using .JuliaCheck.GlobalVariableHelpers: constant_assignments, is_global_constant
    using .JuliaCheck.SyntaxNodeHelpers: find_descendants

    make_node(input::String)::SyntaxNode = parseall(SyntaxNode, input)
    "The `const` nodes of the code, in source order."
    constants(code::String) = find_descendants(n -> kind(n) == K"const", make_node(code))
    "Whether each `const` of the code is a constant of a module, in source order."
    global_flags(code::String) = [is_global_constant(c) for c in constants(code)]
    "The source text of the assignments of each `const` of the code."
    assignments(code::String) = [strip.(sourcetext.(constant_assignments(c))) for c in constants(code)]

    @testset "is_global_constant" begin
        # The file, a module, and the statements that do not open a scope in them.
        @test global_flags("const A = 1") == [true]
        @test global_flags("module M\nconst A = 1\nend") == [true]
        @test global_flags("if a\nconst A = 1\nend") == [true]
        @test global_flags("begin\nconst A = 1\nend") == [true]
        @test global_flags("for i in 1:3\nconst global A = i\nend") == [true]
        @test global_flags("global const A = 1") == [true]
        @test global_flags("const A = 1\nconst B = 2") == [true, true]

        # A function of any form, a macro, and the field of a struct are not at the module level.
        @test global_flags("function f()\nconst A = 1\nend") == [false]
        @test global_flags("f() = (const A = 1)") == [false]
        @test global_flags("g = () -> (const A = 1)") == [false]
        @test global_flags("h() do\nconst A = 1\nend") == [false]
        @test global_flags("macro m()\nconst A = 1\nend") == [false]
        @test global_flags("mutable struct S\nconst items::Int\nend") == [false]
        @test global_flags("Base.@kwdef struct S\nconst items::Int = 1\nend") == [false]

        # Quoted code does not run where it is written.
        @test global_flags("q = quote\nconst A = 1\nend") == [false]
        @test global_flags("q = :(const A = 1)") == [false]
        @test global_flags("@eval const A = 1") == [false]
        @test global_flags("for n in (:A,)\n@eval const \$n = 1\nend") == [false]

        # Only a const statement is one.
        @test !is_global_constant(make_node("A = 1"))
        @test !is_global_constant(make_node("global A = 1"))
    end

    @testset "constant_assignments" begin
        @test assignments("const A = 1") == [["A = 1"]]
        @test assignments("const A::Int = 1") == [["A::Int = 1"]]
        @test assignments("const A, B = 1, 2") == [["A, B = 1, 2"]]
        @test assignments("const A = [1, 2]") == [["A = [1, 2]"]]
        # The keyword global is allowed on either side of const.
        @test assignments("const global A = 1") == [["A = 1"]]
        @test assignments("global const A = 1") == [["A = 1"]]
        @test assignments("const A = 1\nconst B = 2") == [["A = 1"], ["B = 2"]]
        # No value, no assignment: the field of a struct.
        @test assignments("mutable struct S\nconst bits::Vector{UInt64}\nend") == [String[]]
        # Not a const.
        @test isempty(constant_assignments(make_node("A = 1")))
        @test isempty(constant_assignments(make_node("global A = 1")))
        @test isempty(constant_assignments(make_node("")))
    end
end
