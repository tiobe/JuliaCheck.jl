using TestItems: @testitem

@testitem "An assignment to a field or an element declares no global" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis

    "The reports of the rules about globals on `code`, as the line and the reported text."
    function reports(code::String)::Vector{Tuple{Int, String}}
        checks = Analysis.Check[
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
    @test count(==((1, "other")), mixed) == 3
    @test !any(==((1, "holder")), mixed)
end
