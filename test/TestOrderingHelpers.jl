@testitem "OrderingHelpers.jl" begin
    using .JuliaCheck.OrderingHelpers: first_out_of_order

    @testset "names in order" begin
        @test isnothing(first_out_of_order(String[]))
        @test isnothing(first_out_of_order(["a"]))
        @test isnothing(first_out_of_order(["a", "b", "c"]))
        @test isnothing(first_out_of_order(["a_b", "a_c", "ab"]))
    end

    @testset "names that are equal are in order" begin
        @test isnothing(first_out_of_order(["a", "a", "b"]))
        @test isnothing(first_out_of_order(["a", "A"]))
    end

    @testset "the index of the first name out of order is returned" begin
        @test first_out_of_order(["b", "a"]) == 2
        @test first_out_of_order(["a", "c", "b", "d"]) == 3
        # Only the first one, even if later names are out of order too.
        @test first_out_of_order(["c", "b", "a"]) == 2
    end

    @testset "case is ignored" begin
        @test isnothing(first_out_of_order(["a", "B", "c", "D"]))
        @test isnothing(first_out_of_order(["A", "b", "C", "d"]))
        @test first_out_of_order(["b", "A"]) == 2
        @test first_out_of_order(["B", "a"]) == 2
    end

    @testset "accents are ignored" begin
        @test isnothing(first_out_of_order(["café", "école", "naïve", "über", "zebra"]))
        @test first_out_of_order(["über", "naïve"]) == 2
        @test first_out_of_order(["école", "cafe"]) == 2
        # An accented letter goes where its base letter goes, not after "z".
        @test isnothing(first_out_of_order(["école", "foo"]))
        @test first_out_of_order(["foo", "école"]) == 2
        # Same name, with or without accent, or in a different case: in order.
        @test isnothing(first_out_of_order(["cafe", "café", "CAFÉ", "Cafe"]))
        # Precomposed and decomposed forms of the same letter are the same name.
        @test isnothing(first_out_of_order(["école", "e\u0301cole"]))
        @test isnothing(first_out_of_order(["ÉCOLE", "école", "ÜBER"]))
    end

    @testset "letters that are not a base letter plus a mark are compared as they are" begin
        @test isnothing(first_out_of_order(["z", "ø"]))
        @test first_out_of_order(["ø", "z"]) == 2
        @test isnothing(first_out_of_order(["strasse", "straße"]))  # ß is folded to ss
    end

    @testset "any iterable of strings works, including substrings" begin
        @test first_out_of_order(split("b a", ' ')) == 2
        @test isnothing(first_out_of_order(("a", "b")))
    end

    @testset "a generator is evaluated lazily" begin
        evaluated = Int[]
        names = (begin push!(evaluated, i); n end for (i, n) in enumerate(["a", "c", "b", "d"]))
        @test first_out_of_order(names) == 3
        @test evaluated == [1, 2, 3]  # "d" is never looked at
    end
end
