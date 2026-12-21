@testitem "Metaprogramming helpers" begin
    using JuliaSyntax: SyntaxNode, children, parseall, parsestmt, sourcetext
    using .JuliaCheck.MetaprogrammingHelpers: eval_function_callee, eval_macro_range,
        macro_definition_name, metaprogramming_construct

    "All the nodes of the tree of `node`, `node` first."
    function all_nodes(node::SyntaxNode)::Vector{SyntaxNode}
        found = [node]
        for child in something(children(node), SyntaxNode[])
            append!(found, all_nodes(child))
        end
        return found
    end

    "The constructs that the nodes of `code` are, in source order, skipping the nodes that are none."
    function constructs(code::String)::Vector{Symbol}
        found = [metaprogramming_construct(n) for n in all_nodes(parsestmt(SyntaxNode, code))]
        return filter(!isnothing, found)
    end

    "The text of the name of each call of `eval` in `code`."
    function eval_callees(code::String)::Vector{String}
        callees = [eval_function_callee(n) for n in all_nodes(parsestmt(SyntaxNode, code))]
        return [sourcetext(c) for c in callees if !isnothing(c)]
    end

    @testset "a call of eval" begin
        @test eval_callees("eval(ex)") == ["eval"]
        @test eval_callees("Core.eval(m, ex)") == ["Core.eval"]
        @test eval_callees("Base.eval(m, ex)") == ["Base.eval"]
        @test eval_callees("x = eval(Meta.parse(\"1 + 1\"))") == ["eval"]
        @test eval_callees("f(x) = eval(x)") == ["eval"]
        @test eval_callees("function f(x)\n    return Core.eval(Main, x)\nend") == ["Core.eval"]
        @test eval_callees("g(eval(a), Base.eval(b))") == ["eval", "Base.eval"]
        @test eval_callees("eval(eval(ex))") == ["eval", "eval"]
        @test eval_callees("eval(m, ex)") == ["eval"]
    end

    @testset "other ways to write the name of eval" begin
        # A quoted name after the module, and a name in var"...", are the same calls.
        @test eval_callees("Base.:eval(m, ex)") == ["Base.:eval"]
        @test eval_callees("Core.:eval(m, ex)") == ["Core.:eval"]
        @test eval_callees("Base.:(eval)(m, ex)") == ["Base.:(eval)"]
        @test eval_callees("var\"eval\"(ex)") == ["var\"eval\""]
        @test eval_callees("Base.var\"eval\"(m, ex)") == ["Base.var\"eval\""]
        @test eval_callees("x = Core.:eval(m, :(1 + 1))") == ["Core.:eval"]
        @test eval_callees("f(x) = Base.:eval(Foo, x)") == ["Base.:eval"]
        # Their definitions are not calls, and the body is.
        for code in ["Base.:eval(m, x) = 1", "function Base.:eval(m, x) end", "var\"eval\"(x) = 1",
                     "function var\"eval\"(x) end"]
            @test isempty(eval_callees(code))
        end
        @test eval_callees("Base.:eval(m, x) = Core.:eval(m, x)") == ["Core.:eval"]
        # A quoted name without a module calls a symbol, which is an error, and is not eval.
        for code in [":eval(ex)", "(:eval)(ex)", ":(eval)(ex)"]
            @test isempty(eval_callees(code))
        end
        # Another module, or another name, is not eval, quoted or not.
        for code in ["Foo.:eval(ex)", "obj.:eval(ex)", "Base.:evaluate(ex)", "Base.:parse(ex)",
                     "var\"evaluate\"(ex)", "Foo.var\"eval\"(ex)", "Base.var\"parse\"(ex)"]
            @test isempty(eval_callees(code))
        end
    end

    @testset "the definition of eval is not a call of it" begin
        for code in ["eval(x) = 1", "eval(m, x) = 1", "eval(x)::Any = 1", "eval(x) where T = 1",
                     "eval(x::T)::Any where T = 1", "function eval(x) end", "function eval(x)::Any end",
                     "function eval(x) where T end", "function eval(x::T)::Any where T end",
                     "function eval end", "Base.eval(m, x) = 1", "Core.eval(m, x) = 1",
                     "function Base.eval(m, x) end", "macro eval(x) end"]
            @test isempty(eval_callees(code))
        end
        # What the body does is a call.
        @test eval_callees("eval(x) = Core.eval(Foo, x)") == ["Core.eval"]
        @test eval_callees("function eval(x) Base.eval(Foo, x) end") == ["Base.eval"]
        @test eval_callees("eval(x) = eval(x)") == ["eval"]
        # A default value is a call, and so is a call that is in the signature of another function.
        @test eval_callees("f(x = eval(y)) = 1") == ["eval"]
        @test eval_callees("function f(x = eval(y)) end") == ["eval"]
    end

    @testset "what is not a call of the function eval" begin
        for code in ["map(eval, exprs)", "x |> eval", "f(; eval = true)", "obj.eval(ex)",
                     "Foo.Bar.eval(ex)", "m.eval(ex)", "evaluate(ex)", "eval_all(ex)", "evalpoly(x, p)",
                     "Meta.parse(\"1\")", "Meta.eval(ex)", "x.eval", "eval", "@eval ex"]
            @test isempty(eval_callees(code))
        end
    end

    @testset "the kind of metaprogramming" begin
        @test constructs("macro twice(x) end") == [:macro]
        @test constructs("macro twice end") == [:macro]
        @test constructs("@eval f() = 1") == [:eval_macro]
        @test constructs("Base.@eval f() = 1") == [:eval_macro]
        @test constructs("Core.@eval f() = 1") == [:eval_macro]
        @test constructs("eval(ex)") == [:eval_function]
        @test constructs("Core.eval(m, ex)") == [:eval_function]
        # Another macro is a call, and is not meta-programming by itself.
        for code in ["@enum Color RED GREEN", "@inbounds x[1]", "@evalpoly x 1 2", "@test eval_it(x)",
                     "@show x", "Base.@inline f(x)", "f(x)", "x = 1"]
            @test isempty(constructs(code))
        end
        # What is in the macro is its own construct.
        @test constructs("macro m(x)\n    eval(x)\nend") == [:macro, :eval_function]
        @test constructs("function f(x)\n    @eval g() = 1\n    eval(x)\nend") == [:eval_macro, :eval_function]
    end

    @testset "the name of a macro that is defined" begin
        name_of(code) = sourcetext(macro_definition_name(parsestmt(SyntaxNode, code)))
        @test name_of("macro twice(x) end") == "twice"
        @test name_of("macro twice(x::Int, ys...) end") == "twice"
        @test name_of("macro twice end") == "twice"
        @test name_of("macro twice(x)\n    esc(x)\nend") == "twice"
        @test name_of("macro (+)(x) end") == "+"
        @test_throws AssertionError macro_definition_name(parsestmt(SyntaxNode, "function f() end"))
    end

    @testset "the range of the name of @eval" begin
        "The text of the name of the first call of `@eval` in `code`, with the `@`."
        function name_text(code)
            nodes = all_nodes(parseall(SyntaxNode, code))
            node = first(filter(n -> metaprogramming_construct(n) == :eval_macro, nodes))
            return String(codeunits(code)[eval_macro_range(node)])
        end
        # The `@` is part of the name, wherever the call is.
        for (code, text) in [("@eval f() = 1", "@eval"), ("@eval(f())", "@eval"),
                             ("@eval\nf() = 1", "@eval"), ("    @eval f() = 1", "@eval"),
                             ("x = 1; @eval f() = 1", "@eval"), ("y = @eval(f())", "@eval"),
                             ("Base.@eval f() = 1", "Base.@eval"), ("Core.@eval f() = 1", "Core.@eval")]
            @test name_text(code) == text
        end
    end
end
