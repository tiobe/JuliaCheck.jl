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
