@testitem "Floating-point helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, parsestmt, children, kind, sourcetext, @K_str
    include("../src/Properties.jl"); using .Properties: infix_operator_name
    include("../src/SyntaxNodeHelpers.jl")
    include("../src/FloatingPointHelpers.jl"); using .FloatingPointHelpers: infix_call,
        is_float_expression, is_float_type

    function find_first(node::SyntaxNode, predicate::Function)::Union{SyntaxNode, Nothing}
        predicate(node) && return node
        for child in something(children(node), SyntaxNode[])
            found = find_first(child, predicate)
            isnothing(found) || return found
        end
        return nothing
    end
    is_equality(node::SyntaxNode) = kind(node) == K"call" && infix_operator_name(node) == "=="
    # Whether the right operand of the only `==` in `code` is a float, with the rest of the code
    # as the place where it is used.
    function is_float(code::String)::Bool
        comparison = find_first(parseall(SyntaxNode, code), is_equality)
        return is_float_expression(last(children(comparison)))
    end
    # The same for an expression alone, as an operand in a function without variables.
    is_float_operand(expression::String)::Bool = is_float("function f()\n value == $expression\nend")
    in_function(statements::String)::String = "function f()\n$statements\n    value == x\nend"

    @testset "is_float_type" begin
        for code in ["Float16", "Float32", "Float64", "BigFloat", "AbstractFloat", "Base.Float64"]
            @test is_float_type(parsestmt(SyntaxNode, code))
        end
        for code in ["Int", "Real", "Number", "String", "Vector{Float64}", "Union{Float64, Nothing}",
                     "x", "0.1"]
            @test !is_float_type(parsestmt(SyntaxNode, code))
        end
    end

    @testset "literals and constants" begin
        for code in ["0.1", "1e-3", "1.0f0", "-0.5", "0x1p-2", "pi", "π", "ℯ",
                     "Base.pi", "Base.π", "Base.MathConstants.ℯ"]
            @test is_float_operand(code)
        end
        for code in ["1", "-1", "0x10", "\"0.1\"", "'a'", "true", "nothing", "NaN", "Inf", "unknown",
                     "Base.unknown"]
            @test !is_float_operand(code)
        end
    end

    @testset "conversions and functions" begin
        for code in ["Float64(y)", "Float32(y)", "Base.Float64(y)", "float(y)", "sqrt(y)",
                     "Base.sqrt(y)", "log10(y)", "sin(y)", "hypot(y, 2)", "Float64.(y)",
                     "parse(Float64, y)", "convert(Float32, y)", "zero(Float64)", "eps(Float64)",
                     "rand()", "randn()", "rand(Float64)", "randn(Float32)", "rand(rng, Float64)",
                     "Base.rand(Float64)", "Base.zero(Float64)"]
            @test is_float_operand(code)
        end
        for code in ["Int(y)", "round(Int, y)", "parse(Int, y)", "convert(Int, y)", "zero(Int)",
                     "Base.zero(Int)", "rand(1:6)", "length(y)", "abs(y)", "Float64", "unknown(y)"]
            @test !is_float_operand(code)
        end
    end

    @testset "random numbers and arrays of them" begin
        # An array of floats is not a float.
        for code in ["rand(Float64, 3)", "rand(Float64, 3, 3)", "randn(Float64, n)",
                     "randn(Float32, (2, 2))", "rand(rng, Float64, 3)", "rand(rng)", "rand(n)",
                     "rand(Int)", "rand(rng, Int)"]
            @test !is_float_operand(code)
        end
        @test !is_float(in_function("    x = rand(Float64, 10, 10)"))
        @test is_float(in_function("    x = rand(Float64)"))
    end

    @testset "infix_call" begin
        function parts(code::String)
            call = infix_call(parsestmt(SyntaxNode, code))
            return (call[1], map(strip ∘ sourcetext, call[2]))
        end
        @test parts("a + b") == ("+", ["a", "b"])
        @test parts("a .+ b") == ("+", ["a", "b"])
        # A chain of + or * is one call: the operator is only once in the children.
        @test parts("a + b + 0.5") == ("+", ["a", "b", "0.5"])
        @test parts("0.5 + a + b") == ("+", ["0.5", "a", "b"])
        @test parts("a * b * c * 1.5") == ("*", ["a", "b", "c", "1.5"])
        @test parts("a ++ b ++ c") == ("++", ["a", "b", "c"])
        # The chains of the other operators are calls inside calls.
        @test parts("a - b - c") == ("-", ["a - b", "c"])
        @test parts("a + b - c") == ("-", ["a + b", "c"])
        for code in ["a", "f(a, b)", "+(a, b, c)", "f.(a, b)", "-a", "a'", "a == b == c",
                     "a || b", "a = b"]
            @test isnothing(infix_call(parsestmt(SyntaxNode, code)))
        end
    end

    @testset "arithmetic" begin
        for code in ["y + 0.1", "0.1 + y", "y - 0.1", "y * 0.5", "y ^ 0.5", "2.0 ^ y", "y .+ 0.1",
                     "(y + 0.1) * 2", "-(0.5 * y)", "-0.5 * y", "+(0.5 * y)"]
            @test is_float_operand(code)
        end
        # The division of integers is a float, and the sum of them is not.
        for code in ["y / 2", "y / z", "y ./ z"]
            @test is_float_operand(code)
        end
        for code in ["y + 1", "y * 2", "y ^ 2", "y ÷ 2", "y % 2", "-y", "y // 2", "y + z"]
            @test !is_float_operand(code)
        end
        # A chain of + or * is one call with all the operands, and any of them can be the float.
        for code in ["a + b + 0.5", "0.5 + a + b", "a + 0.5 + b", "a + b + c + 0.5", "2 * y * 0.5",
                     "a * b * c * 1.5", "-(a + b + 0.5)", "(a + b + 0.5) * 2", "a + b - 0.5",
                     "a - b - 0.5"]
            @test is_float_operand(code)
        end
        for code in ["a + b + 1", "a + b + c", "a * b * 2", "a * b * c", "a + b - 1",
                     "a ++ b ++ 0.5"]
            @test !is_float_operand(code)
        end
        @test is_float(in_function("    x = price * quantity * 1.1"))
        @test !is_float(in_function("    x = price * quantity * 2"))
        # A type assertion shows the type.
        @test is_float_operand("(y::Float64)")
        @test !is_float_operand("(y::Int)")
    end

    @testset "parameters" begin
        for parameters in ["x::Float64", "x::AbstractFloat", "x::Float32 = 1", "x = 0.5",
                           "z, x = 0.5", "z; x = 0.5", "z; x::Float64 = 1", "z::Int, x::Float64"]
            @test is_float("function f($parameters)\n    value == x\nend")
        end
        for parameters in ["x", "x::Int", "x::Real", "x::Int = 0.5", "x = 1", "z, x", "z; x = 1",
                           "z::Float64", "z = 0.5", "x::Union{Float64, Nothing}"]
            @test !is_float("function f($parameters)\n    value == x\nend")
        end
        # In a function of the short form, a method of a module and a macro.
        @test is_float("f(x::Float64) = value == x")
        @test is_float("Base.f(x::Float64) = value == x")
        @test is_float("macro f(x::Float64)\n    value == x\nend")
        # In a function without parameters or without a body.
        @test !is_float("function f()\n    value == x\nend")
        @test !is_float("function f end\nvalue == x")
    end

    @testset "local variables" begin
        for statements in ["    x = 0.5", "    x = y / 2", "    x = 0.5 * y", "    x = Float64(y)",
                           "    x::Float64 = 1", "    local x::Float32", "    x = 1\n    x = 0.5",
                           "    x = 0.5\n    x = 1", "    x = y\n    y = 0.5", "    x = y\n    y = x + 0.1",
                           "    y = 0.5\n    z = y * 2\n    x = z - 1", "    if y\n        x = 0.5\n    end",
                           "    for i in y\n        x = 0.5\n    end"]
            @test is_float(in_function(statements))
        end
        for statements in ["    x = 1", "    x = y", "    x = y + 1", "    x::Int = 0.5",
                           "    local x::Int", "    y = 0.5", "    x = y\n    y = x", "    x = 1\n    x::Int = 2",
                           "    x = \"0.5\"", "    x = nothing", "    x = [0.5]", "    x = (0.5, 1)"]
            @test !is_float(in_function(statements))
        end
        # A broadcast fills the array that the variable already is.
        for statements in ["    x .= 0.5", "    x = zeros(3)\n    x .= 0.5", "    @. x = 0.5",
                           "    x, y .= 0.5, 1"]
            @test !is_float(in_function(statements))
        end
        # It does not change what the declaration shows.
        @test is_float(in_function("    x = 0.5\n    x .= 1"))
    end

    @testset "names of values" begin
        # A keyword argument and a field of a named tuple declare no variable.
        for statements in ["    g(x=0.5)", "    g(; x=0.5)", "    g.(y; x=0.5)", "    g(y; x=0.5) do z\n    end",
                           "    y = (x=0.5,)", "    y = (x=0.5, z=1)", "    y = (; x=0.5)"]
            @test !is_float(in_function(statements))
        end
        # So they do not hide the variable of the scope around either.
        @test is_float("const x = 0.5\nfunction f()\n    g(x=1)\n    value == x\nend")
        # The default of a parameter is still a declaration, whatever the form of the function.
        for code in ["function f(x=0.5)::Bool where T\n    value == x\nend", "f(x=0.5) = value == x",
                     "function (x=0.5)\n    value == x\nend", "(x=0.5) -> value == x",
                     "(z; x=0.5) -> value == x",
                     "function (z; x::Float64)\n    value == x\nend", "x::Float64 -> value == x"]
            @test is_float(code)
        end
    end

    @testset "destructuring" begin
        for statements in ["    x, y = 0.5, 1", "    y, x = 1, 0.5", "    (x, y) = (0.5, 1)",
                           "    x, y = 0.5, 1, 2", "    y, (z, x) = 1, (2, 0.5)",
                           "    x::Float64, y = z", "    x, y::Int = 0.5, 1",
                           "    local x, y = 0.5, 1", "    let (x, y) = (0.5, 1)\n    end",
                           "    x, rest... = 0.5, 1, 2", "    x = 0\n    x, y = y, 0.5",
                           "    x, y = z / 2, 1"]
            @test is_float(in_function(statements))
        end
        # The values that are not known, and the ones that are not floats.
        for statements in ["    x, y = 1, 0.5", "    x, y = f()", "    x, y = z", "    x, y = [0.5, 1]",
                           "    x::Int, y = 0.5, 1", "    y, x... = 0.5, 1, 2", "    (; x, y) = obj",
                           "    x, y = y, x", "    x, y = 0.5", "    x, y = z..., 0.5"]
            @test !is_float(in_function(statements))
        end
        # A destructuring declares the variable, so it hides the one of the scope around.
        @test !is_float("const x = 0.5\nfunction f()\n    x, y = 1, 2\n    value == x\nend")
        @test !is_float("const x = 0.5\nfunction f()\n    x, y = g()\n    value == x\nend")
        @test is_float("const x = 1\nfunction f()\n    x, y = 0.5, 1\n    value == x\nend")
        # The updates of a function inside are still there.
        @test is_float("function f()\n    x, y = 1, 2\n    g() = (x += 0.5)\n    value == x\nend")
    end

    @testset "updates" begin
        for statements in ["    x = 0\n    x += 0.5", "    x = 0\n    x -= 0.5", "    x = 1\n    x *= 0.5",
                           "    x = 1\n    x /= 2", "    x = 1\n    x ^= 0.5", "    x = 0.5\n    x += 1",
                           "    x = 0\n    x += y / 2", "    x = 0\n    x += 0.5 * y", "    x += 0.5",
                           "    x = 1\n    x /= y", "    x = 0\n    for i in y\n        x += 0.5\n    end",
                           "    x = 0\n    if y\n        x += 0.5\n    end", "    x = 0\n    x *= Float64(y)",
                           "    x = 0\n    z = y\n    z += 0.5\n    x += z",
                           "    x = y = 0\n    x += 0.5", "    x = (y += 0.5)",
                           "    local x = 0\n    x += 0.5", "    global x = 0\n    global x += 0.5"]
            @test is_float(in_function(statements))
        end
        for statements in ["    x = 0\n    x += 1", "    x = 0\n    x += y", "    x = 0\n    x ÷= 2",
                           "    x = 7\n    x %= 2", "    x = 1\n    x -= 1", "    x = 0\n    x //= 2",
                           "    x = 0\n    x .+= 0.5", "    x = zeros(3)\n    x .+= 0.5",
                           "    x = zeros(3)\n    x ./= 2", "    x = [0]\n    x[1] += 0.5",
                           "    x = 0\n    x.a += 0.5", "    y = 0\n    y += 0.5", "    x += 1",
                           "    x = 0\n    x |= 1", "    x = 0\n    x <<= 1", "    x = 0\n    x += \"0.5\"",
                           "    x = y\n    y = 0\n    y += 1", "    x = y\n    y = x\n    y += 1"]
            @test !is_float(in_function(statements))
        end
        # An update is also an expression, with the value of the operation.
        @test is_float_operand("(y += 0.5)")
        @test is_float_operand("(y /= 2)")
        # With the variable that is updated, if it is a float.
        @test is_float("function f()\n    y = 0.5\n    value == (y += 1)\nend")
        @test !is_float("function f()\n    y = 0\n    value == (y += 1)\nend")
        @test !is_float_operand("(y += 1)")
        @test !is_float_operand("(y .+= 0.5)")
        @test !is_float_operand("(y ÷= 2)")
        # A search that is going round in circles ends.
        @test !is_float(in_function("    x += x"))
        @test !is_float(in_function("    x = y\n    y = x\n    x += y"))
        @test is_float(in_function("    x += x * 0.5"))
        @test is_float(in_function("    x = y\n    y = x\n    x += 0.5"))
    end

    @testset "updates and the scopes around" begin
        # The update of a variable of the scope around is not a variable of its own...
        @test is_float("x = 0.5\nfunction f()\n    global x\n    x += 1\n    value == x\nend")
        @test is_float("function f()\n    x = 0.5\n    g() = (x += 1; value == x)\nend")
        @test is_float("function f()\n    x = 0.5\n    map(y) do z\n        x += 1\n        value == x\n    end\nend")
        # ... but it counts as one of them.
        @test is_float("x = 0\nfunction f()\n    global x\n    x += 0.5\n    value == x\nend")
        @test is_float("function f()\n    x = 0\n    g() = (x += 0.5; value == x)\nend")
        @test !is_float("x = 0\nfunction f()\n    global x\n    x += 1\n    value == x\nend")
        @test !is_float("function f()\n    x = 0\n    g() = (x += 1; value == x)\nend")
        # A declaration of its own hides the one around, as the assignment does.
        @test !is_float("x = 0.5\nfunction f()\n    x = 1\n    x += 1\n    value == x\nend")
        @test !is_float("x = 0.5\nfunction f(x)\n    x += 1\n    value == x\nend")
        @test is_float("x = 0.5\nfunction f(x::Float64)\n    value == x\nend")
        @test is_float("x = 0\nfunction f(x)\n    x += 0.5\n    value == x\nend")
        # The variables of a scope that is not the one around are not seen.
        @test !is_float("function g()\n    x = 0.5\nend\nfunction f()\n    x += 1\n    value == x\nend")
    end

    @testset "updates in the scopes inside" begin
        # A function, a lambda or a block that updates the variable of the scope around changes it.
        @test is_float("function f()\n    x = 0\n    g() = (x += 0.5)\n    value == x\nend")
        @test is_float("function f()\n    x = 0\n    function g()\n        x += 0.5\n    end\n    value == x\nend")
        @test is_float("function f(y)\n    x = 0\n    foreach(i -> x += 0.5, y)\n    value == x\nend")
        @test is_float("function f(y)\n    x = 0\n    foreach(y) do i\n        x += 0.5\n    end\n    value == x\nend")
        @test is_float("function f()\n    x = 1\n    g() = (x /= 2)\n    value == x\nend")
        # Also the one that is in a function of a function.
        @test is_float("function f()\n    x = 0\n    function g()\n        h() = (x += 0.5)\n    end\n    value == x\nend")
        # And the variable of the module, from a function that does not update it.
        @test is_float("x = 0\nfunction f()\n    global x\n    x += 0.5\nend\nfunction g()\n    value == x\nend")
        @test is_float("x = 0\nfunction f()\n    global x\n    x += 0.5\nend\nvalue == x")
        # An update by an integer, by broadcasting or of an element is not a float.
        @test !is_float("function f()\n    x = 0\n    g() = (x += 1)\n    value == x\nend")
        @test !is_float("function f()\n    x = 0\n    g() = (x .+= 0.5)\n    value == x\nend")
        @test !is_float("function f()\n    x = [0]\n    g() = (x[1] += 0.5)\n    value == x\nend")
        # A function that has a variable of its own updates that one, as the assignments do.
        @test !is_float("function f()\n    x = 0\n    g() = (x = 1; x += 0.5)\n    value == x\nend")
        @test !is_float("function f()\n    x = 0\n    g(x) = (x += 0.5)\n    value == x\nend")
        @test !is_float("function f()\n    x = 0\n    g(x::Int) = (x += 0.5)\n    value == x\nend")
        @test !is_float("function f()\n    x = 0\n    g() = (local x = 0; x += 0.5)\n    value == x\nend")
        @test !is_float("function f(y)\n    x = 0\n    foreach(x -> x += 0.5, y)\n    value == x\nend")
        @test !is_float("function f(y)\n    x = 0\n    foreach(y) do x\n        x += 0.5\n    end\n    value == x\nend")
        # The scope that has the variable hides the updates of the ones inside it.
        @test !is_float("function f()\n    x = 0\n    function g(x)\n        h() = (x += 0.5)\n    end\n    value == x\nend")
        # The variable of another function, and of a module inside, is not changed.
        @test !is_float("function f()\n    x = 0\nend\nfunction g()\n    x = 0\n    x += 0.5\nend\nfunction h()\n    x = 0\n    value == x\nend")
        @test !is_float("x = 0\nmodule M\n    x += 0.5\nend\nvalue == x")
        @test !is_float("x = 0\nstruct S\n    y::Int\nend\nvalue == x")
        # The search ends if an update depends on the variable.
        @test is_float("function f()\n    x = 0\n    g() = (x += x * 0.5)\n    value == x\nend")
        @test !is_float("function f()\n    x = 0\n    g() = (x += x)\n    value == x\nend")
        @test !is_float("function f()\n    x = y\n    g() = (y += x)\n    value == x\nend")
        # The use is in the function that updates, and in another one.
        @test is_float("function f()\n    x = 0\n    g() = (x += 0.5; value == x)\nend")
        @test is_float("function f()\n    x = 0\n    g() = (x += 0.5)\n    h() = value == x\nend")
    end

    @testset "variables of other scopes" begin
        # A function sees the variables of the module, and the variables hide them.
        @test is_float("const x = 0.5\nfunction f()\n    value == x\nend")
        @test is_float("x::Float64 = 1\nfunction f()\n    value == x\nend")
        @test is_float("module M\nconst x = 0.5\nfunction f()\n    value == x\nend\nend")
        @test !is_float("const x = 0.5\nfunction f(x)\n    value == x\nend")
        @test !is_float("const x = 0.5\nfunction f()\n    x = 1\n    value == x\nend")
        @test !is_float("const x = 1\nfunction f()\n    value == x\nend")
        # The innermost declaration decides.
        @test is_float("const x = 1\nfunction f()\n    x = 0.5\n    value == x\nend")
        # A variable of a function is not seen by another one, nor by the code around it.
        @test !is_float("function g()\n    x = 0.5\nend\nfunction f()\n    value == x\nend")
        @test !is_float("function f()\n    function g()\n        x = 0.5\n    end\n    value == x\nend")
        @test !is_float("function f()\n    g = () -> (x = 0.5)\n    value == x\nend")
        # The module around a module is not seen.
        @test !is_float("module A\nconst x = 0.5\nmodule B\nfunction f()\n    value == x\nend\nend\nend")
        # Functions and lambdas inside a function see its variables.
        @test is_float("function f()\n    x = 0.5\n    g(y) = value == x\nend")
        @test is_float("function f()\n    x = 0.5\n    function g(y)\n        value == x\n    end\nend")
        @test is_float("function f(y)\n    x = 0.5\n    map(y) do z\n        value == x\n    end\nend")
        @test is_float("function f(y)\n    x = 0.5\n    map(z -> value == x, y)\nend")
        @test !is_float("function f(y)\n    x = 0.5\n    map(x -> value == x, y)\nend")
        @test !is_float("function f(y)\n    x = 0.5\n    map(y) do x\n        value == x\n    end\nend")
        @test !is_float("function f(y)\n    x = 0.5\n    map((z, x) -> value == x, y)\nend")
    end

    @testset "parameters of a lambda or a block" begin
        @test is_float("map((x::Float64) -> value == x, y)")
        @test is_float("map(y) do x::Float64\n    value == x\nend")
        @test is_float("map(y) do z, x::Float64\n    value == x\nend")
        @test !is_float("map(x -> value == x, y)")
        @test !is_float("map((x::Int) -> value == x, y)")
        @test !is_float("map(y) do x::Int\n    value == x\nend")
    end

    @testset "variables that depend on each other" begin
        # The search ends, whatever the definitions are.
        @test !is_float(in_function("    x = y\n    y = x"))
        @test !is_float(in_function("    x = x"))
        @test !is_float(in_function("    x = y\n    y = z\n    z = x"))
        @test is_float(in_function("    x = x + 0.1"))
        @test is_float(in_function("    x = y\n    y = z\n    z = x\n    z = 0.5"))
    end

    @testset "a node without the code around it" begin
        # There are no scopes to look for the variable in.
        @test !is_float_expression(parsestmt(SyntaxNode, "x"))
        @test is_float_expression(parsestmt(SyntaxNode, "0.5"))
        @test is_float_expression(parsestmt(SyntaxNode, "x + 0.5"))
    end
end
