using TestItems: @testitem

@testitem "Rule documentation" begin
    # Every rule has a page in docs/rules, linked from the README, with examples that
    # the rule reports (bad style) or does not report (good style).
    include(joinpath(dirname(@__DIR__), "scripts", "CheckRuleDocs.jl"))
    problems = CheckRuleDocs.check_docs()
    foreach(println, problems)
    @test isempty(problems)
end
