@testitem "Redefinition helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, first_byte, kind, @K_str
    using .JuliaCheck.RedefinitionHelpers: are_alternatives, constant_names, module_identity
    using .JuliaCheck.SyntaxNodeHelpers: find_descendants

    make_node(input::String)::SyntaxNode = parseall(SyntaxNode, input)
    "The nodes of the code that have the given kind, in source order."
    nodes_of_kind(code::String, node_kind) = find_descendants(n -> kind(n) == node_kind, make_node(code))
    "The names that each `const` of the code defines, in source order."
    names(code::String) = [string.(constant_names(c)) for c in nodes_of_kind(code, K"const")]

    @testset "module_identity" begin
        file_level, inside_module = nodes_of_kind("const A = 1\nmodule M\nconst A = 2\nend", K"const")
        @test module_identity(file_level) == 0
        @test module_identity(inside_module) > 0

        # The constants of one module share the identity, and those of two modules do not.
        first_module, second_module = [
            only(nodes_of_kind(code, K"const")) for code in
            ["module M\nconst A = 1\nend", "\n\nmodule N\nconst A = 1\nend"]
        ]
        @test module_identity(first_module) != module_identity(second_module)
        same_module = nodes_of_kind("module M\nconst A = 1\nconst B = 2\nend", K"const")
        @test module_identity(same_module[1]) == module_identity(same_module[2])

        # The innermost module is the one that counts.
        inner, outer = nodes_of_kind("module M\nmodule N\nconst A = 1\nend\nconst B = 2\nend", K"const")
        @test module_identity(inner) != module_identity(outer)
    end

    @testset "are_alternatives" begin
        alternatives(code::String) = are_alternatives(nodes_of_kind(code, K"const")...)

        # Only one branch of an if, an elseif and an else runs.
        @test alternatives("if a\nconst X = 1\nelse\nconst X = 2\nend")
        @test alternatives("if a\nconst X = 1\nelseif b\nconst X = 2\nend")
        branches = nodes_of_kind("if a\nconst X = 1\nelseif b\nconst X = 2\nelse\nconst X = 3\nend", K"const")
        @test are_alternatives(branches[1], branches[2])
        @test are_alternatives(branches[1], branches[3])
        @test are_alternatives(branches[2], branches[3])

        # Two definitions in the same branch run one after the other.
        @test !alternatives("if a\nconst X = 1\nconst X = 2\nelse\nend")
        # A definition outside the if is not an alternative to one in it, before or after.
        @test !alternatives("const X = 1\nif a\nconst X = 2\nend")
        @test !alternatives("if a\nconst X = 1\nend\nconst X = 2")
        # Definitions that are not in an if at all.
        @test !alternatives("const X = 1\nconst X = 2")

        # Alternatives that are nested in the branches of another if.
        nested = nodes_of_kind(
            "if a\nif b\nconst X = 1\nelse\nconst X = 2\nend\nelse\nconst X = 3\nend", K"const")
        @test are_alternatives(nested[1], nested[2])
        @test are_alternatives(nested[1], nested[3])
        @test are_alternatives(nested[2], nested[3])
        # Two ifs after each other are not alternatives of each other.
        @test !alternatives("if a\nconst X = 1\nend\nif b\nconst X = 2\nend")
    end

    @testset "constant_names" begin
        @test names("const A = 1") == [["A"]]
        @test names("const A::Int = 1") == [["A"]]
        @test names("const A, B = 1, 2") == [["A", "B"]]
        @test names("const (A, B) = 1, 2") == [["A", "B"]]
        @test names("const A::Int, B = 1, 2") == [["A", "B"]]
        @test names("const Alias = Union{Int, Nothing}") == [["Alias"]]
        @test names("const V = [1, 2]") == [["V"]]

        # The keyword global is allowed on either side of const.
        @test names("const global A = 1") == [["A"]]
        @test names("global const A = 1") == [["A"]]
        @test names("const global A, B = 1, 2") == [["A", "B"]]

        # The names are in source order, one list for each const.
        @test names("const A = 1\nconst B = 2\nconst C, D = 3, 4") == [["A"], ["B"], ["C", "D"]]

        # A name that is computed is not an identifier, and defines nothing.
        @test names("@eval const \$name = 1") == [String[]]
        @test names("@eval const \$(Symbol(\"A\", i)) = 1") == [String[]]

        # A const field of a struct has no value, so it has no name that gets one.
        @test names("mutable struct S\nconst bits::Vector{UInt64}\nend") == [String[]]
        # A const field with a default value is an assignment: the rule leaves the struct out.
        @test names("Base.@kwdef struct S\nconst x::Int = 3\nend") == [["x"]]
    end

    @testset "constant_names of a node that is not a const" begin
        @test isempty(constant_names(make_node("A = 1")))
        @test isempty(constant_names(only(nodes_of_kind("global A = 1", K"global"))))
        @test isempty(constant_names(make_node("")))
    end
end
