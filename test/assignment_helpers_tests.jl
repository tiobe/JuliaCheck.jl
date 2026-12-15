@testitem "Assignment helpers" begin
    using JuliaSyntax: SyntaxNode, parseall, children, kind, @K_str
    include("../src/Properties.jl"); using .Properties: haschildren, is_assignment, is_named_union

    # Parse the whole input, as the checker does: the statements then have the file as parent.
    make_node(input::String)::SyntaxNode = parseall(SyntaxNode, input)
    "`node` and all the nodes below it."
    function with_descendants(node::SyntaxNode)::Vector{SyntaxNode}
        nodes = [node]
        if haschildren(node)
            for child in children(node)
                append!(nodes, with_descendants(child))
            end
        end
        return nodes
    end
    "The nodes of kind `=` in `code`, in source order."
    equals_nodes(code::String) = filter(n -> kind(n) == K"=", with_descendants(make_node(code)))

    @testset "is_assignment" begin
        for code in ["a = 1", "a, b = 1, 2", "a .= 1", "const a = 1", "global a = 1", "x = y = 2"]
            @test all(is_assignment, equals_nodes(code))
        end
        # The bare `=` token is a leaf, so it has no left and right side: it is not an assignment.
        # Treating it as one made the symbol table fail on `first(children(node))`.
        for code in [":(=)", "x = :(=)", "const x = :(=)"]
            token = last(equals_nodes(code))
            @test !haschildren(token)
            @test !is_assignment(token)
        end
    end

    @testset "is_named_union" begin
        for code in ["const A = Union{Int, Missing}", "const A{T} = Union{T, Nothing}",
                     "const A::Type = Union{Int, Missing}", "global const A = Union{Int, Missing}",
                     "const global A = Union{Int, Missing}"]
            @test is_named_union(first(equals_nodes(code)))
        end
        # `where` clauses wrap the union in one node each: they must not hide it.
        for code in ["const A = Union{T, Nothing} where T", "const A = Union{T, S} where {T, S}",
                     "const A = Union{T, S} where T where S", "const A{T} = Union{T, Nothing} where T",
                     "const A::Type = Union{T, Nothing} where T", "global const A = Union{T, Nothing} where T",
                     "const global A = Union{T, Nothing} where T"]
            @test is_named_union(first(equals_nodes(code)))
        end
        # Not a `const`, or the value is not a `Union{...}`.
        for code in ["A = Union{Int, Missing}", "global A = Union{Int, Missing}",
                     "const A = Vector{Int}", "const A = Union", "const A = 1",
                     "A = Union{T, Nothing} where T", "const A = Vector{T} where T",
                     "const A = Union where T"]
            @test !is_named_union(first(equals_nodes(code)))
        end
        # Known limitation: only a single name is recognized, not a tuple of names, whatever the value.
        for code in ["const A, B = Union{Int, Missing}, Union{Int, Nothing}",
                     "const A, B = Union{Int, Missing}", "const (A, B) = Union{Int, Missing}",
                     "const (A,) = Union{Int, Missing}", "global const A, B = Union{Int, Missing}"]
            @test !is_named_union(first(equals_nodes(code)))
        end
        # Malformed code that parses, but has no name on the left: `get_assignee` would throw on it.
        for code in ["const 1 = Union{Int, Missing}", "const \"s\" = Union{Int, Missing}",
                     "const ((),) = Union{Int, Missing}"]
            @test !is_named_union(first(equals_nodes(code)))
        end
        # The bare `=` token has no children to look at: it must be rejected, not fail.
        @test !is_named_union(last(equals_nodes("const A = :(=)")))
    end
end
