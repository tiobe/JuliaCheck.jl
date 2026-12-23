using TestItems: @testitem

@testitem "An assignment to a field or an element declares no global" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    "The reports of the rules about globals on `code`, as the line and the reported text."
    function reports(code::String)::Vector{Tuple{Int, String}}
        checks = Analysis.AbstractCheck[
            Analysis.AvoidGlobalVariables.Check(),
            Analysis.GlobalNonConstVariablesShouldHaveTypeAnnotations.Check(),
            Analysis.GlobalVariablesUpperSnakeCase.Check(),
            Analysis.PreferConstVariablesOverNonConstGlobalVariables.Check(),
        ]
        violations = Analysis.run_analysis(SourceFile(code), checks)
        return [(v.linepos[1], code[v.bufferrange]) for v in violations]
    end

    for code in (
        "settings.values[1] = 2", "holder.field = 3", "table[1] = 2", "a.b.c = 1",
        "holder.field::Int = 1", "holder.field::Int", "a.x, b[1] = 1, 2",
    )
        @test isempty(reports(code))
    end

    # The variable that is declared next to a field is still reported, and only it.
    mixed = reports("(holder.field, other) = 1, 2")
    @test count(==((1, "other")), mixed) == 4
    @test !any(==((1, "holder")), mixed)
end

@testitem "The parameters of a type alias are not assignees" begin
    using JuliaSyntax: SyntaxNode, parsestmt
    using JuliaCheck: SyntaxNodeHelpers
    using .SyntaxNodeHelpers: get_all_assignees

    names(code::String) = string.(get_all_assignees(parsestmt(SyntaxNode, code)))

    @test names("A{T} = Vector{T}") == ["A"]
    @test names("A{T,I<:Tuple{Vararg{Int}}} = Array{T,2}") == ["A"]
    @test names("A{T} where T = Vector{T}") == ["A"]
    @test names("x::Vector{Int} = []") == ["x"]
    @test names("a, b::Dict{K,V}, c... = f()") == ["a", "b", "c"]
    @test names("(; a, b) = f()") == ["a", "b"]
end

@testitem "A parametric type alias is a constant" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    function reports(code::String)::Vector{String}
        checks = Analysis.AbstractCheck[
            Analysis.AvoidGlobalVariables.Check(),
            Analysis.GlobalNonConstVariablesShouldHaveTypeAnnotations.Check(),
            Analysis.GlobalVariablesUpperSnakeCase.Check(),
            Analysis.PreferConstVariablesOverNonConstGlobalVariables.Check(),
            Analysis.LocationOfGlobalVariables.Check(),
            Analysis.AvoidHardCodedNumbers.Check(),
        ]
        return [Analysis.id(v.check) for v in Analysis.run_analysis(SourceFile(code), checks)]
    end

    for code in (
        "A{T} = Vector{T}", "A{T<:Real} = Vector{T}", "global A{T} = Vector{T}",
        "Matrices{T} = Array{T,2}", "struct P{T} end\nf() = 1\nPoints{T} = Vector{P{T}}",
    )
        @test isempty(reports(code))
    end

    # Without parameters the name is an ordinary variable.
    @test "avoid-global-variables" in reports("alias = Vector{Int}")
end
