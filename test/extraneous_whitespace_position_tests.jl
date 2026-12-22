@testitem "Extraneous whitespace is not checked at a position without a node" begin
    using JuliaCheck: Analysis

    # `find_syntaxnode_at_position` gives `nothing` for a position outside the tree.
    @test !Analysis.AvoidExtraneousWhitespaceBetweenOpenAndCloseCharacters._should_check(nothing)
end
