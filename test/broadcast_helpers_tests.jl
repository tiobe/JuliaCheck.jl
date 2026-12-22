@testitem "Broadcasting in the macro @." begin
    using JuliaSyntax: GreenNode, SyntaxNode, children, kind, parseall, parsestmt, @KSet_str
    using .JuliaCheck.Properties: is_broadcasting, is_broadcasting_assignment, is_dot_macro_call
    using .JuliaCheck.Properties: is_dotted_by_macro

    "All the nodes of the tree of `node`, `node` first."
    function all_nodes(node::SyntaxNode)::Vector{SyntaxNode}
        found = [node]
        for child in something(children(node), SyntaxNode[])
            append!(found, all_nodes(child))
        end
        return found
    end

    "What `predicate` is for each assignment of `code`, `=` and an update like `+=`, in order."
    function per_assignment(predicate::Function, code::String)::Vector{Bool}
        nodes = all_nodes(parseall(SyntaxNode, code))
        return [predicate(n) for n in nodes if kind(n) in KSet"= op="]
    end

    @testset "the calls of the macro" begin
        macro_call(code) = is_dot_macro_call(parsestmt(SyntaxNode, code))
        @test macro_call("@. y = a * b")
        @test macro_call("Base.@. a + b")
        @test macro_call("@__dot__ y = a * b")
        @test macro_call("Base.Broadcast.@__dot__ y = a * b")
        @test !macro_call("@eval y = a * b")
        @test !macro_call("@views y .= a")
        @test !macro_call("y .= a .* b")
    end

    @testset "an assignment in the macro is broadcast" begin
        @test per_assignment(is_dotted_by_macro, "@. y = a * b") == [true]
        @test per_assignment(is_dotted_by_macro, "@. y += 1") == [true]
        @test per_assignment(is_dotted_by_macro, "@__dot__ y = a") == [true]
        @test per_assignment(is_dotted_by_macro, "Base.@. y[1:2] = a") == [true]
        @test per_assignment(is_dotted_by_macro, "@. begin\n    y = a\n    z = b\nend") ==
            [true, true]
        # The macro is on a statement that is in a function, which it is not part of.
        @test per_assignment(is_dotted_by_macro, "function f(y, a)\n    @. y = a\nend") == [true]
    end

    @testset "an assignment that is not in the macro" begin
        @test per_assignment(is_dotted_by_macro, "y = a * b") == [false]
        @test per_assignment(is_dotted_by_macro, "y += 1") == [false]
        @test per_assignment(is_dotted_by_macro, "@views y = a") == [false]
        @test per_assignment(is_dotted_by_macro, "function f(y, a)\n    y = a\nend") == [false]
        # The macro comes after the assignment, and has nothing to do with it.
        @test per_assignment(is_dotted_by_macro, "begin\n    y = a\n    @. z\nend") == [false]
    end

    @testset "what the macro does not dot" begin
        # What is interpolated is left as it is.
        @test per_assignment(is_dotted_by_macro, "@. y = a + \$(z = 1)") == [true, false]
        # The bindings of a let are not dotted, and what is in its body is.
        @test per_assignment(is_dotted_by_macro, "@. let t = a + b\n    y = t\nend") ==
            [false, true]
    end

    @testset "is_broadcasting: the dots that are written, and the macro" begin
        @test per_assignment(is_broadcasting, "y .= a") == [true]
        @test per_assignment(is_broadcasting, "y .+= a") == [true]
        @test per_assignment(is_broadcasting, "@. y = a") == [true]
        @test per_assignment(is_broadcasting, "y = a") == [false]
        @test per_assignment(is_broadcasting, "y += a") == [false]
    end

    @testset "is_broadcasting_assignment" begin
        @test per_assignment(is_broadcasting_assignment, "y .= a") == [true]
        @test per_assignment(is_broadcasting_assignment, "@. y = a") == [true]
        @test per_assignment(is_broadcasting_assignment, "y = a") == [false]
    end

    @testset "a node of a green tree has no parents to look at" begin
        # `is_broadcasting` is for the nodes that have a parent: the others are a clear
        # `MethodError`, and not a `FieldError` that only shows for a node without a dot.
        for code in ("y = a", "y .= a")
            green = first(children(parseall(GreenNode, code)))
            @test_throws MethodError is_broadcasting(green)
            @test_throws MethodError is_dotted_by_macro(green)
        end
    end
end

@testitem "Broadcast helpers" begin
    using JuliaSyntax: SyntaxNode, children, parsestmt
    using .JuliaCheck.BroadcastHelpers: BroadcastDots, broadcast_dots, is_broadcast_root
    using .JuliaCheck.BroadcastHelpers: needs_dot_macro

    "All the nodes of the tree of `node`, `node` first."
    function all_nodes(node::SyntaxNode)::Vector{SyntaxNode}
        found = [node]
        for child in something(children(node), SyntaxNode[])
            append!(found, all_nodes(child))
        end
        return found
    end

    "The broadcasts that are at the top of the tree of `code`, in the order of the source."
    roots(code::String) = filter(is_broadcast_root, all_nodes(parsestmt(SyntaxNode, code)))

    "The dots of the only broadcast in `code`."
    function dots(code::String)::BroadcastDots
        found = roots(code)
        @assert length(found) == 1 "Expected one broadcast in [$code], got $(length(found))."
        return broadcast_dots(only(found))
    end

    "Whether each broadcast of `code` needs the macro, in order."
    needs(code::String)::Vector{Bool} = [needs_dot_macro(r) for r in roots(code)]

    @testset "the top of a broadcast" begin
        @test length(roots("a .* b .+ c")) == 1
        @test length(roots("y = a .* b .+ c .* d")) == 1
        @test length(roots("y .= a .* b .+ c")) == 1
        @test length(roots("sum(a .* b .+ c)")) == 1
        # A call that is not a broadcast ends a broadcast.
        @test length(roots("(a .+ b) * (c .+ d)")) == 2
        @test length(roots("a .+ b[c .* d]")) == 2
        @test isempty(roots("a + b"))
        @test isempty(roots("sum(a)"))
        @test isempty(roots("@. y = a * b + c"))
    end

    @testset "the dots of an operator" begin
        @test dots("a .+ b") == BroadcastDots(1, 0)
        @test dots("a .* b .+ c .* d .+ a .* d") == BroadcastDots(5, 0)
        @test dots(".-a .+ b") == BroadcastDots(2, 0)
        @test dots(".!a .&& b") == BroadcastDots(2, 0)
        @test dots("a .&& b .|| c") == BroadcastDots(2, 0)
        @test dots("a .^ 2 .+ x.field .* b") == BroadcastDots(3, 0)
    end

    @testset "the dots of a function" begin
        @test dots("sin.(a)") == BroadcastDots(0, 1)
        @test dots("f.(g.(h.(a)))") == BroadcastDots(0, 3)
        @test dots("sin.(a) .+ cos.(b)") == BroadcastDots(1, 2)
        @test dots("f.(a, b; k = 1)") == BroadcastDots(0, 1)
    end

    @testset "the dot of an assignment is not a dot" begin
        @test dots("y .= a") == BroadcastDots(0, 0)
        @test dots("y .+= a .* b") == BroadcastDots(1, 0)
        @test dots("y .= a .* b .+ c") == BroadcastDots(2, 0)
        @test dots("y .= sin.(a)") == BroadcastDots(0, 1)
    end

    @testset "three dots or more, with an operator" begin
        @test needs("y = a .* b .+ c .* d .+ a .* d") == [true]
        @test needs("y .= a .* b .+ c .* d") == [true]
        @test needs("a .+ b .+ c .+ d") == [true]
        @test needs("sin.(a) .+ cos.(b)") == [true]
        @test needs("sum(a .* b .+ c .* d)") == [true]
        @test needs("y .= a .* b .+ c") == [false]
        @test needs("a .+ b .+ c") == [false]
        @test needs("a .+ b") == [false]
        @test needs("y .= a") == [false]
        @test needs("a .* b .+ c .* d") == [true]
    end

    @testset "a chain of functions has no operator" begin
        @test needs("f.(g.(h.(a)))") == [false]
        @test needs("Quaternion.(Float64.(a), Float64.(b), Float64.(c), Float64.(d))") == [false]
        @test needs("f.(g.(h.(a))) .+ b") == [true]
    end

    @testset "the macro cannot write the dots" begin
        # `sum` and `size` have no dot, and the macro would give them one.
        @test needs("a .* b .+ sum(c) .* d") == [false]
        @test needs("a .* b .+ c .* d .+ size(e)") == [false]
        @test needs("a .* b .+ c .* d .+ e[length(f)]") == [false]
        # `1:n` is not dotted by the macro, and `range(1, n)` is: it is a call.
        @test needs("a .* b .+ c .* d .+ range(1, n)") == [false]
        @test needs("a .* b .+ c .* d .+ (x && y)") == [false]
        @test needs("a .* b .+ c .* d .+ (x < y < z)") == [false]
        @test needs("a .* b .+ c .* d .+ @view(e[1:2])") == [false]
        @test needs("a .* b .+ c .* d .+ e'") == [false]
        # The macro dots the tests of a type, `T .<: U`, and a product that is written `2x`.
        @test needs("a .* b .+ c .* d .+ (T <: U)") == [false]
        @test needs("a .* b .+ c .* d .+ (T >: U)") == [false]
        @test needs("a .* b .+ c .* d .+ 2e") == [false]
        @test needs("a .* b .+ c .* d .+ 2(e)") == [false]
        # An update, `x += 1`, is an assignment that the macro dots as well, as `x = 1` is.
        @test needs("a .* b .+ c .* d .+ (x = 1)") == [false]
        @test needs("a .* b .+ c .* d .+ (x += 1)") == [false]
        @test needs("a .* b .+ c .* d .+ (x ⊻= 1)") == [false]
        # A call that is not at the top, and an operator that is not in the code, are fine.
        @test needs("sum(a .* b .+ c .* d)") == [true]
        @test needs("a .* b .+ c .* d .+ e[1:n]") == [true]
        @test needs("a .* b .+ c .* d .+ e[2:end]") == [true]
        @test needs("a .* b .+ c .* d .+ e.field") == [true]
        @test needs("a .* b .+ c .* d .+ e[:, 1]") == [true]
        @test needs("a .* b .+ c .* d .+ (x ? 1 : 2)") == [true]
        # A keyword argument is not an assignment.
        @test needs("f.(a, b; k = 1) .+ d .* e") == [true]
    end

    @testset "a broadcast in the macro" begin
        @test needs("@. a * b + c * d + a * d") == Bool[]
        @test needs("@. y = a * b + c * d + a * d") == Bool[]
        @test needs("@__dot__ y = a * b + c * d + a * d") == Bool[]
        # The dots that are written in the macro are the ones that the macro is given.
        @test needs("@. a * (b .+ c .+ d .+ e)") == [false]
        @test needs("y = @. a * (b .+ c .+ d .+ e)") == [false]
    end
end

@testitem "The macro @. is read as the dots that it writes" begin
    import IOCapture
    using JuliaSyntax: SyntaxNode, children, kind, parsestmt, @K_str
    using .JuliaCheck.FloatingPointHelpers: is_float_expression
    using .JuliaCheck.IterationHelpers: incremented_name

    "The number of reports of the rule `rule` in `code`."
    function reports(rule::String, code::String)::Int
        mktempdir() do dir
            file = joinpath(dir, "Example.jl")
            write(file, code)
            result = IOCapture.capture() do
                JuliaCheck.main(["--no-config", "--enable", rule, "--", file])
            end
            return count("Rule: $rule.", result.output)
        end
    end

    "The update in `code`: `x += 0.5` and `x .+= 0.5` are one, and so is the argument of `@. x += 0.5`."
    function update(code::String)::SyntaxNode
        statement = parsestmt(SyntaxNode, code)
        return kind(statement) == K"macrocall" ? last(children(statement)) : statement
    end

    @testset "an update of an array is not an update of a number" begin
        @test is_float_expression(update("x += 0.5"))
        @test !is_float_expression(update("x .+= 0.5"))
        @test !is_float_expression(update("@. x += 0.5"))
    end

    @testset "an increase of a broadcast is not an increase of a counter" begin
        @test incremented_name(update("i += 1")) == :i
        @test isnothing(incremented_name(update("i .+= 1")))
        @test isnothing(incremented_name(update("@. i += 1")))
    end

    # The same function in the two ways to write a broadcast, and the rule that tells them
    # apart: each pair is reported the same, and the first of them is reported at least once.
    function same_reports(rule::String, dotted::String, in_macro::String)::Int
        @test count('\n', dotted) == count('\n', in_macro)
        count_dotted = reports(rule, dotted)
        @test count_dotted == reports(rule, in_macro)
        return count_dotted
    end

    @testset "a function that changes an argument needs an exclamation mark" begin
        rule = "exclamation-mark-in-function-identifier-if-mutating"
        dotted = "function fill_in(y, a)\n    y .= a .* 2\n    return y\nend\n"
        in_macro = "function fill_in(y, a)\n    @. y = a * 2\n    return y\nend\n"
        @test same_reports(rule, dotted, in_macro) == 1
        # An argument is not changed when the function changes the contents of a field.
        dotted = "function fill_in(p, a)\n    p.coords .= a .* 2\n    return p\nend\n"
        in_macro = "function fill_in(p, a)\n    @. p.coords = a * 2\n    return p\nend\n"
        @test same_reports(rule, dotted, in_macro) == 0
    end

    @testset "a function changes the first argument only" begin
        rule = "functions-mutate-only-zero-or-one-arguments"
        dotted = "function fill_in!(y, z, a)\n    y .= a\n    z .= a\n    return y\nend\n"
        in_macro = "function fill_in!(y, z, a)\n    @. y = a\n    @. z = a\n    return y\nend\n"
        @test same_reports(rule, dotted, in_macro) == 1
    end

    @testset "a struct is not mutable if a field is not given a value" begin
        rule = "prefer-immutable-structs"
        header = "mutable struct Point\n    coords::Vector{Float64}\n    count::Int\nend\n"
        dotted = header * "function reset!(p::Point, a)\n    p.coords .= a\n    p.count .+= 1\nend\n"
        in_macro = header * "function reset!(p::Point, a)\n    @. p.coords = a\n    @. p.count += 1\nend\n"
        @test same_reports(rule, dotted, in_macro) == 1
        # A field that is given a value is a reason for the struct to be mutable.
        @test reports(rule, header * "function reset!(p::Point)\n    p.count = 1\nend\n") == 0
    end

    @testset "a global statement for a variable that the function does not assign" begin
        rule = "no-global-in-functions-unless-changed"
        header = "STATE = zeros(3)\n\nfunction fill_in(a)\n    global STATE\n"
        dotted = header * "    STATE .= a\n    return nothing\nend\n"
        in_macro = header * "    @. STATE = a\n    return nothing\nend\n"
        @test same_reports(rule, dotted, in_macro) == 1
        # Assigning the variable needs the statement.
        @test reports(rule, header * "    STATE = a\n    return nothing\nend\n") == 0
    end
end
