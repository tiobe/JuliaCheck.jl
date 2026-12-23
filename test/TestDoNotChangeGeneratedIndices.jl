@testitem "DoNotChangeGeneratedIndices.jl" begin
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.DoNotChangeGeneratedIndices: Check

    function violations(text)
        source = SourceFile(text; filename="test_file.jl")

        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check()])
    end

    @testset "modifications in else, elseif, and catch branches" begin
        @test length(violations("""
            for i in 1:10
                if i == 1
                    println(i)
                else
                    i = 2
                end
            end
            """)) == 1

        @test length(violations("""
            for i in 1:10
                if i == 1
                    println(i)
                elseif i == 2
                    i = 3
                end
            end
            """)) == 1

        @test length(violations("""
            for i in 1:10
                try
                    println(i)
                catch
                    i = 4
                end
            end
            """)) == 1
    end

    "The lines of the violations of the code, in the order that they are reported."
    lines(text) = [v.linepos[1] for v in violations(text)]
    "The text of each violation, taken from the code."
    function covered(text)
        return [String(codeunits(text)[v.bufferrange]) for v in violations(text)]
    end

    @testset "modifications in finally, else of a try, begin and deep branches" begin
        @test lines("""
            for i in 1:10
                try
                    println(i)
                finally
                    i = 5
                end
            end
            """) == [5]

        # The else clause of a try is its own part of the tree.
        @test lines("""
            for i in 1:10
                try
                    println(i)
                catch
                    println("error")
                else
                    i = 1
                finally
                    println("done")
                end
            end
            """) == [7]

        @test lines("""
            for i in 1:10
                begin
                    i = 6
                end
            end
            """) == [3]

        # In a while in an elseif, and in an if in a catch in an else.
        @test lines("""
            for i in 1:10
                if i > 1
                    if i > 2
                        println(i)
                    elseif i > 3
                        while i < 5
                            i = 11
                        end
                    else
                        try
                            println(i)
                        catch err
                            if err isa Exception
                                i = 12
                            end
                        end
                    end
                end
            end
            """) == [7, 14]

        # The last of a chain of elseif, and its else.
        @test lines("""
            for i in 1:10
                if i == 1
                    println(1)
                elseif i == 2
                    println(2)
                elseif i == 3
                    i = 3
                else
                    i = 4
                end
            end
            """) == [7, 9]
    end

    @testset "compound assignments" begin
        for operator in ["+=", "-=", "*=", "/=", "÷=", "%=", "^=", "&=", "|=", "<<="]
            @test lines("""
                for i in 1:10
                    i $operator 1
                end
                """) == [2]
        end
        @test covered("for i in 1:10\n    i += 1\nend\n") == ["i"]
        # Also in a branch, and a broadcast one.
        @test lines("""
            for i in eachindex(xs)
                if i == 1
                    println(i)
                else
                    i -= 1
                end
                i .+= 1
            end
            """) == [5, 7]
        # What is changed is another variable.
        @test isempty(lines("""
            for i in 1:10
                total += i
                j *= 2
            end
            """))
    end

    @testset "an assignment that is part of an expression" begin
        # In a condition, in the operand of && and ||, in ?:, and in a call of a macro.
        @test lines("""
            for i in 1:10
                if (i = 21) > 0
                    println(i)
                end
            end
            """) == [2]
        @test lines("""
            for i in 1:10
                i > 3 && (i = 7)
                i < 2 || (i = 8)
                j = i > 2 ? (i = 9) : 0
            end
            """) == [2, 3, 4]
        @test lines("""
            for i in 1:10
                @inbounds i = 22
                @views if i > 1
                    i = 23
                end
            end
            """) == [2, 4]
        # The body of a let, if the let does not make a variable with the name.
        @test lines("""
            for i in 1:10
                let k = 1
                    i = 24
                end
            end
            """) == [3]
        # The right side of an assignment can assign too.
        @test lines("""
            for i in 1:10
                j = (i = 25)
            end
            """) == [2]
    end

    @testset "assignments that give a value to more than the variable" begin
        @test lines("""
            for i in 1:10
                i, j = j, i
            end
            """) == [2]
        @test lines("""
            for i in 1:10
                j, i = 1, 2
                (a, (b, i)) = (1, (2, 3))
                k, rest... = values
                i, tail... = values
            end
            """) == [2, 3, 5]
        @test lines("""
            for i in 1:10
                (; i, j) = values
                i::Int = 5
            end
            """) == [2, 3]
        # The text of the report is the variable, and not the whole assignment.
        @test covered("for i in 1:10\n    j, i = 1, 2\nend\n") == ["i"]
    end

    @testset "loops that generate more than one variable" begin
        @test lines("""
            for i in 1:3, j in 1:3
                if i == 1
                    i = 16
                else
                    j = 17
                end
            end
            """) == [3, 5]
        # Only the variables that are generated, and what a loop makes of the other kinds.
        @test lines("""
            for k in values, j in 1:3
                k = 1
                j = 2
            end
            """) == [3]
        @test lines("""
            for (i, x) in enumerate(xs), j in eachindex(ys)
                i = 1
                x = 2
                j = 3
            end
            """) == [2, 4]
    end

    @testset "the element of an enumerate is not the generated index" begin
        @test lines("""
            for (i, x) in enumerate(xs)
                if i == 1
                    x = 18
                else
                    i = 19
                end
            end
            """) == [5]
    end

    @testset "a variable with the same name in an inner loop" begin
        # An inner loop that generates it is checked on its own: once, and not twice.
        @test lines("""
            for i in 1:3
                for i in 1:2
                    i = 14
                end
            end
            """) == [3]
        @test lines("""
            for i in 1:3
                if true
                    for i in 1:2
                        i = 15
                    end
                end
            end
            """) == [4]
        # One that does not generate it is about its own variable.
        @test isempty(lines("""
            for i in 1:3
                for i in values
                    i = 5
                end
            end
            """))
        @test isempty(lines("""
            for i in 1:3
                for (a, i) in pairs(values), b in 1:2
                    i = 5
                end
            end
            """))
        # An inner loop with other variables still belongs to the index of the outer one.
        @test lines("""
            for i in 1:3
                for j in values
                    i = 6
                end
            end
            """) == [3]
    end

    @testset "code that does not assign the index of the loop" begin
        # A variable of the same name in a let, a catch and a local declaration.
        @test isempty(lines("""
            for i in 1:3
                let i = 1
                    i = 2
                end
                let k = 1, i = 2
                    i = 3
                end
                let i
                    i = 4
                end
                try
                    println(i)
                catch i
                    i = 5
                end
            end
            """))
        @test isempty(lines("""
            for i in 1:3
                if true
                    local i = 5
                    i = 6
                end
                if true
                    local j, i
                    i = 7
                    i += 1
                end
            end
            """))
        # The code before a local declaration of the name, in the same block, is the index's.
        @test lines("""
            for i in 1:3
                i = 1
                local i
                i = 2
            end
            """) == [2]
        # A function, a closure, a macro, a comprehension and quoted code run apart from the loop.
        @test isempty(lines("""
            for i in 1:3
                f(x) = (i = x)
                g = x -> (i = x)
                h = function (x) i = x end
                foreach(values) do x
                    i = x
                end
                macro m() i = 1 end
                all = [(i = x) for x in values]
                gen = sum((i = x) for x in values)
                quoted = :(i = 1)
                block = quote i = 2 end
                @eval i = 3
            end
            """))
        # A part of the variable, a keyword of a call, and a named tuple.
        @test isempty(lines("""
            for i in 1:3
                i[1] = 2
                i.field = 3
                values[i] = 4
                f(i = 1)
                f(; i = 2)
                pair = (i = 1, j = 2)
                local_i = i
                x = i == 3
            end
            """))
        # A loop that does not generate an index is not looked at.
        @test isempty(lines("""
            for name in names
                name = 1
            end
            for line in eachline(file)
                line = strip(line)
            end
            """))
    end

    @testset "loops over keys and pairs" begin
        @test covered("""
            for key in keys(d)
                key = lowercase(key)
            end
            for (index, value) in pairs(values)
                value = 2
                index += 1
            end
            """) == ["key", "index"]
    end
end
