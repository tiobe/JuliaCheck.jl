@testitem "Type alias helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, kind, @K_str
    using .JuliaCheck.Properties: is_named_union
    using .JuliaCheck.SyntaxNodeHelpers: find_descendants
    using .JuliaCheck.TypeAliasHelpers: BASE_TYPE_NAMES, is_type_alias, known_type_names,
        uses_known_type

    "Whether each assignment in the code is a type alias, in source order."
    function aliases(code::String)::Vector{Bool}
        root = parseall(SyntaxNode, code)
        known = known_type_names(root)
        return [is_type_alias(a, known) for a in find_descendants(n -> kind(n) == K"=", root)]
    end

    "Whether the only assignment in the code is a type alias."
    is_alias(code::String)::Bool = aliases(code) == [true]

    @testset "a parameterized type" begin
        for code in ["const A = Vector{Int}", "const A = Stack{Scope}", "const A = Tuple{}",
                     "const A = Dict{String, Vector{Int}}", "const A = Base.Dict{String, Int}",
                     "const A = Union{Int, Nothing}", "const A = Union{}", "const A = Type{<:Number}",
                     "const A = NTuple{3, Int}", "const A = Val{:name}"]
            @test is_alias(code)
        end
    end

    @testset "a parameterized type with where clauses" begin
        for code in ["const A = Vector{T} where T", "const A = Union{T, Nothing} where T",
                     "const A = Union{T, S} where {T, S}", "const A = Vector{T} where T where S",
                     "const A = Array{T, 1} where T <: Number"]
            @test is_alias(code)
        end
    end

    @testset "the name has a type annotation, parameters or the keyword global" begin
        for code in ["const A::Type = Vector{Int}", "const A{T} = Vector{T}",
                     "const A{T, S} = Dict{T, S}", "global const A = Vector{Int}",
                     "const global A = Vector{Int}", "const A::Type = Int"]
            @test is_alias(code)
        end
    end

    @testset "the name of a type of Core or Base" begin
        for code in ["const A = Int", "const A = Float64", "const A = String", "const A = Any",
                     "const A = Function", "const A = Vector", "const A = Dict", "const A = Cint",
                     "const A = Base.Int", "const A = Core.Int64", "const A = Base.Dict"]
            @test is_alias(code)
        end
        @test "Int" in BASE_TYPE_NAMES
        @test !("Workqueues" in BASE_TYPE_NAMES)
    end

    @testset "the name of a type that the file declares" begin
        for declaration in ["struct Scope end", "mutable struct Scope\n x::Int\nend",
                            "struct Scope{T}\n x::T\nend", "struct Scope <: Number end",
                            "struct Scope{T} <: AbstractVector{T}\n x::T\nend",
                            "abstract type Scope end", "abstract type Scope{T} <: Number end",
                            "primitive type Scope 8 end", "Base.@kwdef struct Scope\n x::Int\nend"]
            @test aliases("$declaration\nconst A = Scope") == [true]
        end
        # The order does not matter, and nor does the module that declares it.
        @test aliases("const A = Scope\nstruct Scope end") == [true]
        @test aliases("module M\nstruct Scope end\nend\nconst A = Scope") == [true]
    end

    @testset "the name of an alias that the file defines" begin
        @test aliases("const A = Vector{Int}\nconst B = A\nconst C = B") == [true, true, true]
        @test aliases("const B = A\nconst A = Vector{Int}") == [true, true]
        @test aliases("const A = Int\nconst B = A") == [true, true]
        @test aliases("const B = A\nconst A = B") == [false, false]
        @test aliases("const A = 1\nconst B = A") == [false, false]
    end

    @testset "not a type alias" begin
        for code in ["A = Vector{Int}", "A::Type = Vector{Int}", "local A = Vector{Int}",
                     "const A = 1", "const A = \"text\"", "const A = other_name", "const A = f(x)",
                     "const A = Vector{Int}()", "const A = Vector{Int}(undef, 3)", "const A = typeof(1)",
                     "const A = Foo.Bar", "const A = Mod.Int", "const A = Base.foo", "const A = Base.Base.Int",
                     "const A = @NamedTuple{a::Int}", "const A = [Int]", "const A = (Int, Float64)",
                     "const A = Int[]", "const A = Union", "const A = T where T"]
            @test !is_alias(code)
        end
        # A name that is not that of a type of Base, and is not declared as a type.
        @test aliases("function Scope() end\nconst A = Scope") == [false]
        @test aliases("Scope = Vector{Int}\nconst A = Scope") == [false, false]
    end

    @testset "a tuple of names, and a chain of assignments" begin
        @test aliases("const A, B = Vector{Int}, Set{Int}") == [false]
        @test aliases("const (A, B) = Vector{Int}, Set{Int}") == [false]
        # The inner assignment is not that of a constant, and the outer one has an assignment as its value.
        @test aliases("const A = B = Vector{Int}") == [false, false]
    end

    @testset "a field is not an alias" begin
        @test aliases("a.b = Vector{Int}") == [false]
        @test aliases("a[1] = Vector{Int}") == [false]
        @test aliases("function f()\n x = Vector{Int}\nend") == [false]
    end

    @testset "every named union is a type alias" begin
        for code in ["const A = Union{Int, Missing}", "const A = Union{T, Nothing} where T",
                     "const A = Union{T, S} where T where S", "const A{T} = Union{T, Nothing}",
                     "global const A = Union{Int, Missing}", "const global A = Union{Int, Missing}",
                     "const A::Type = Union{Int, Missing}", "const my_union = Union{Int, Missing}",
                     "const MY_UNION = Union{Int, Missing}", "const A = Union{}"]
            root = parseall(SyntaxNode, code)
            assignment = only(find_descendants(n -> kind(n) == K"=", root))
            @test is_named_union(assignment)
            @test is_type_alias(assignment)
        end
    end

    @testset "an alias that uses a type that the file declares" begin
        code = join([
            "struct Point end",
            "const Points = Vector{Point}",
            "const Numbers = Vector{Int}",
            "const Cloud = Points",
            "const Optional = Union{T, Nothing} where T",
            "const Pair = Tuple{Point, Point}",
            "const Same = Point",
            "const Base = Int",
            "const Origin = Point()",
            "const Count = 3",
        ], "\n")
        root = parseall(SyntaxNode, code)
        known = known_type_names(root)
        assignments = find_descendants(n -> kind(n) == K"=", root)
        @test [uses_known_type(a, known) for a in assignments] ==
            [true, false, true, false, true, true, false, true, false]
        # Only an assignment has a value.
        @test !uses_known_type(root, known)
    end

    @testset "the name that a declaration gives" begin
        # The name is the one that is written in the head, with `{...}` and `<: ...` left out.
        for code in ["struct Foo end", "mutable struct Foo end", "struct Foo{T} end",
                     "struct Foo <: Bar end", "struct Foo{T<:Number} <: Bar{T} end",
                     "abstract type Foo end", "abstract type Foo{T} <: Bar end",
                     "primitive type Foo 8 end", "primitive type Foo <: Bar 8 end",
                     "Base.@kwdef struct Foo\n x::Int = 1\nend"]
            @test known_type_names(parseall(SyntaxNode, code)) == Set(["Foo"])
        end
        # A name that is interpolated, or that is qualified, is not a name that is written: the
        # first identifier of the head is a variable, or a module, and it is not a type.
        for code in ["@eval struct \$name end", "quote\n struct \$T end\nend",
                     "@eval struct \$(esc(typename)){T} <: Bar end",
                     "@eval struct \$(name){T} end", "@eval abstract type \$name end",
                     "@eval primitive type \$(Symbol(\"X\", i)) 8 end",
                     "struct Base.Foo end", "abstract type Base.Foo end"]
            @test isempty(known_type_names(parseall(SyntaxNode, code)))
        end
        # So a constant whose value is that name is not an alias of a type.
        @test aliases("@eval struct \$name end\nconst A = name") == [false]
    end

    @testset "the names that the walk of the file collects" begin
        # A type is known wherever it is declared: in a function and in quoted code too.
        known = known_type_names(parseall(SyntaxNode,
            "function f()\n struct InFunction end\nend\nquote\n struct Quoted end\nend"))
        @test "InFunction" in known
        @test "Quoted" in known
        # A constant is a definition only at the level of a module, also inside a block or a
        # module, but not in a function, a struct, a macro, an anonymous function or quoted code.
        for code in ["const A = Vector{Int}", "begin\n const A = Vector{Int}\nend",
                     "module M\n const A = Vector{Int}\nend", "if true\n const A = Vector{Int}\nend",
                     "const global A = Vector{Int}", "global const A = Vector{Int}"]
            @test "A" in known_type_names(parseall(SyntaxNode, code))
        end
        for code in ["function f()\n const A = Vector{Int}\nend", "f() = (const A = Vector{Int})",
                     "macro m()\n const A = Vector{Int}\nend", "g = () -> (const A = Vector{Int})",
                     "quote\n const A = Vector{Int}\nend", "Base.@kwdef struct S\n const A = Vector{Int}\nend",
                     "foo() do\n const A = Vector{Int}\nend"]
            @test !("A" in known_type_names(parseall(SyntaxNode, code)))
        end
        # A constant of a module level, that is after one that holds code that is not.
        @test "B" in known_type_names(parseall(SyntaxNode,
            "function f()\n const A = Vector{Int}\nend\nconst B = Vector{Int}"))
    end

    @testset "the known names are those of the file of the node" begin
        root = parseall(SyntaxNode, "struct Scope end\nconst A = Scope\nconst B = Other")
        known = known_type_names(root)
        @test "Scope" in known
        @test "A" in known
        @test !("B" in known)
        @test !("Other" in known)
        assignments = find_descendants(n -> kind(n) == K"=", root)
        # Without the names, they are looked up in the file of the node.
        @test [is_type_alias(a) for a in assignments] == [true, false]
    end

    @testset "the names are collected once for each file" begin
        using .JuliaCheck.Analysis: AnalysisContext, GreenLeaf, known_types
        ctxt = AnalysisContext(parseall(SyntaxNode, "struct Scope end\nconst Alias = Scope"), GreenLeaf[])
        known = known_types(ctxt)
        @test known == Set(["Scope", "Alias"])
        # The same set again, and not another walk of the tree.
        @test known_types(ctxt) === known
        # Another file has its own names.
        other = AnalysisContext(parseall(SyntaxNode, "struct Other end"), GreenLeaf[])
        @test known_types(other) == Set(["Other"])
        @test known_types(ctxt) === known
    end
end
