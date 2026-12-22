@testitem "Struct and field helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, parsestmt, children, kind, @K_str
    include("../src/Properties.jl"); using .Properties: get_field_name, get_macro_name,
        get_struct_field_names, get_struct_fields, is_eval_call, is_interpolated, is_mutable_struct,
        is_quoted_code
    include("../src/SyntaxNodeHelpers.jl"); using .SyntaxNodeHelpers: find_descendants,
        get_assigned_field_names

    make_node(input::String)::SyntaxNode = parseall(SyntaxNode, input)
    struct_node(code::String) = first(find_descendants(n -> kind(n) == K"struct", make_node(code)))

    @testset "is_mutable_struct" begin
        for code in ["mutable struct Door end", "Base.@kwdef mutable struct Options\n retries::Int = 3\nend"]
            @test is_mutable_struct(struct_node(code))
        end
        for code in ["struct Door end", "Base.@kwdef struct Options\n retries::Int = 3\nend"]
            @test !is_mutable_struct(struct_node(code))
        end
        @test !is_mutable_struct(make_node("abstract type Container end"))
    end

    # The first statement of the code.
    statement(code::String) = first(children(make_node(code)))

    @testset "get_macro_name" begin
        # The name is the same with and without the module that qualifies it.
        for (code, name) in ["@eval f()" => "@eval", "Base.@eval f()" => "@eval",
                             "Core.@eval f()" => "@eval", "@atomic count::Int" => "@atomic",
                             "Base.@atomic count::Int" => "@atomic",
                             "Base.Threads.@spawn work()" => "@spawn", "@inbounds x[1] = 2" => "@inbounds"]
            @test get_macro_name(statement(code)) == name
        end
        # Not a macro call.
        for code in ["f(x)", "x = 1", "Base.f(x)", "x"]
            @test isnothing(get_macro_name(statement(code)))
        end
    end

    @testset "is_eval_call" begin
        for code in ["@eval struct Point end", "Base.@eval struct Point end", "Core.@eval f()"]
            @test is_eval_call(statement(code))
        end
        # Another macro, a function, and a name that only starts like `@eval`.
        for code in ["@evalpoly x 1 2", "eval(:(x + 1))", "Base.eval(m, :(x + 1))", "@inbounds x[1] = 2"]
            @test !is_eval_call(statement(code))
        end
    end

    @testset "is_quoted_code" begin
        for code in ["quote\n x = 1\nend", ":(x = 1)", "@eval x = 1", "Base.@eval x = 1",
                     "Core.@eval struct Generated end"]
            @test any(is_quoted_code, find_descendants(_ -> true, make_node(code)))
        end
        for code in ["x = 1", "@inbounds x = 1", "function f()\n x = 1\nend", "@evalpoly x 1 2"]
            @test !any(is_quoted_code, find_descendants(_ -> true, make_node(code)))
        end
    end

    @testset "is_interpolated" begin
        # The identifier `name` in the code, and whether it is part of an interpolation.
        interpolated(code::String, name::String) = is_interpolated(first(find_descendants(
            n -> kind(n) == K"Identifier" && string(n) == name, make_node(code))))
        @test interpolated("struct \$T end", "T")
        @test interpolated("struct \$(Symbol(prefix, \"Point\")) end", "Symbol")
        @test interpolated("@generate mutable struct \$T\n x::Int\nend", "T")
        @test !interpolated("struct Point end", "Point")
        @test !interpolated("struct Point\n x::Int\nend", "x")
    end

    @testset "get_struct_fields" begin
        fields = get_struct_fields(struct_node("""
            mutable struct Employee
                "The badge number."
                badge::Int
                const name
                @atomic visits::Int
                Employee() = new(0, "", 0)
                function Employee(badge)
                    new(badge, "", 0)
                end
            end"""))
        # The docstring is stripped and the inner constructors are left out.
        @test kind.(fields) == [K"::", K"const", K"macrocall"]
    end

    @testset "get_field_name" begin
        field_name(code::String) = get_field_name(first(get_struct_fields(struct_node(code))))
        for (declaration, name) in ["badge::Int" => "badge", "visits" => "visits",
                                    "\"The badge.\" badge::Int" => "badge", "const badge::Int" => "badge",
                                    "\"The badge.\" const badge" => "badge", "@atomic badge::Int" => "badge",
                                    "badge::Int = 1" => "badge", "const badge::Int = 1" => "badge",
                                    # `var"..."` writes a name that is not an identifier.
                                    "var\"odd name\"::Int" => "odd name", "const var\"odd name\"" => "odd name",
                                    "@atomic var\"odd name\"::Int" => "odd name"]
            # The result is the identifier node itself, so a violation can point at it.
            node = field_name("mutable struct Employee\n $declaration\nend")
            @test kind(node) == K"Identifier"
            @test string(node) == name
        end
        # A macro call without a declaration has no name.
        @test isnothing(field_name("mutable struct Employee\n @badge\nend"))
    end

    @testset "get_struct_field_names" begin
        field_names(code::String) = get_struct_field_names(struct_node(code))
        @test field_names("struct Point\n x\n y::Int\n tags::Vector{T}\nend") == ["x", "y", "tags"]
        @test field_names("struct Door end") == []
        # A docstring, `const`, `@atomic` and a default value do not hide the name.
        @test field_names("mutable struct Employee\n \"The badge.\" badge::Int\n const name\n @atomic visits::Int\nend") ==
            ["badge", "name", "visits"]
        @test field_names("Base.@kwdef mutable struct Options\n retries::Int = 3\n verbose = false\n const port::Int = 80\nend") ==
            ["retries", "verbose", "port"]
        # Inner constructors are not fields.
        @test field_names("struct Point\n x::Int\n Point() = new(0)\n function Point(x)\n new(x)\n end\nend") ==
            ["x"]
        # `var"..."` writes a name that is not an identifier.
        @test field_names("struct Odd\n var\"odd name\"::Int\n var\"plain\"\n x\nend") ==
            ["odd name", "plain", "x"]
    end

    @testset "get_assigned_field_names" begin
        # The left-hand side of the assignment.
        assigned(code::String) = get_assigned_field_names(first(children(parsestmt(SyntaxNode, code))))
        @test assigned("point.x = 1") == ["x"]
        @test assigned("point.x::Int = 1") == ["x"]
        @test assigned("point.x, line.slope, total = 1, 2, 3") == ["x", "slope"]
        @test assigned("(point.x, (line.slope, total)) = (1, (2, 3))") == ["x", "slope"]
        # A splat in the targets assigns the field as well, as in `(first, point.rest...) = values`.
        @test assigned("(point.x, line.rest...) = (1, 2, 3)") == ["x", "rest"]
        @test assigned("(total, point.rest...) = (1, 2, 3)") == ["rest"]
        @test isempty(assigned("(total, rest...) = (1, 2, 3)"))
        # Not a field: a variable, or the contents of a field. `point.origin.x = 1` assigns
        # `x` of the origin, not `origin`.
        @test isempty(assigned("total = 1"))
        @test isempty(assigned("point.coordinates[1] = 1"))
        @test assigned("point.origin.x = 1") == ["x"]
        # `point.:x` and `point.var"x"` are the same field as `point.x`: the name is wrapped in a
        # `quote` or a `var` node.
        @test assigned("point.:x = 1") == ["x"]
        @test assigned("point.var\"x\" = 1") == ["x"]
        @test assigned("point.var\"odd name\" = 1") == ["odd name"]
        @test assigned("point.:x, line.var\"slope\" = 1, 2") == ["x", "slope"]
        # A name that is computed is not a name.
        @test isempty(assigned("point.:(x + 1) = 1"))
        @test isempty(assigned("point.\$name = 1"))
    end
end

@testitem "prefer-immutable-structs needs-mutability functions" begin
    import IOCapture

    "The number of reports of `prefer-immutable-structs` in `code`."
    function reports(code::String)::Int
        mktempdir() do dir
            file = joinpath(dir, "Example.jl")
            write(file, code)
            result = IOCapture.capture() do
                JuliaCheck.main(["--enable", "prefer-immutable-structs", "--", file])
            end
            return count("Rule: prefer-immutable-structs.", result.output)
        end
    end

    counter = "mutable struct Counter\n    n::Int\nend\n"
    # The control: nothing in the file changes the field, so the struct is reported.
    @test reports(counter) == 1

    # Each of these changes a field, or needs a mutable object, without the syntax
    # `counter.n = value`, and none of them needs an `@atomic` field. Any of them exempts the
    # file. One file for each name, as a file with one of them is not checked at all.
    names = ["setfield!", "modifyfield!", "swapfield!", "replacefield!", "setfieldonce!",
             "setproperty!", "modifyproperty!", "swapproperty!", "replaceproperty!",
             "setpropertyonce!", "finalizer", "pointer_from_objref"]
    @testset "$name" for name in names
        @test reports(counter * "$name(Counter(1), :n, 2)\n") == 0
        @test reports(counter * "Base.$name(Counter(1), :n, 2)\n") == 0
    end
end
