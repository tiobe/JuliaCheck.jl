@testitem "Violation Printers" begin
    import IOCapture

    normalize(text) = strip(replace(text, "\r\n" => "\n", "\\" => "/")) * "\n"
    cd("res") do
        printers = JuliaCheck.Output.get_available_printers()
        @test length(printers) >= 3
        @testset for printer in printers
            printer_cmd = JuliaCheck.Output.shorthand(printer)
            printer_file = "ViolationPrinter-$(printer_cmd).out"
            val_file = "ViolationPrinter-$(printer_cmd).val"
            args = [
                "--output",
                printer_cmd,
                "--outputfile",
                printer_file,
                "--enable",
                "do-not-set-variables-to-inf",
                "do-not-set-variables-to-nan",
                "--",
                "ViolationPrinters/file_1.jl",
                "ViolationPrinters/file_2.jl",
            ]
            # The summary of a GitHub job is not for what this test reports.
            result = withenv("GITHUB_STEP_SUMMARY" => nothing) do
                IOCapture.capture() do
                    JuliaCheck.main(args)
                end
            end
            actual::String = normalize(result.output)
            actualfile::String = val_file * ".actual"
            expected::String = normalize(read(val_file, String))

            if actual == expected
                if isfile(actualfile)
                    rm(actualfile)
                end
            else
                write(actualfile, actual)
            end
            @test actual == expected

            if JuliaCheck.Output.requiresfile(printer)
                expected_output_file = "ViolationPrinter-$(printer_cmd).out.val"
                file_output = normalize(read(printer_file, String))
                expected_output = normalize(read(expected_output_file, String))
                @test file_output == expected_output
            end
        end
    end
end

@testitem "Golden File Tests" begin
    import IOCapture

    function get_test_files(checkfile_name::AbstractString)::Vector{String}
        if isdir(checkfile_name)
            files = map(relpath -> joinpath(checkfile_name, relpath), filter(endswith(".jl"), [f for (_, _, fs) in walkdir(checkfile_name) for f in fs]))
            return files
        else
            return [checkfile_name]
        end
    end

    normalize(text) = strip(replace(text, "\r\n" => "\n", "\\" => "/")) * "\n"
    camel_to_kebab(s::String) = lowercase(replace(s, r"(?<!^)([A-Z])" => s"-\1"))

    all_checks = filter(f -> !startswith(f, "_") && endswith(f, ".jl"), map(basename, readdir(joinpath(dirname(@__DIR__), "checks"))))

    # cd into res so that '>> Processing file 'SingleModuleFile.jl'...' does not change to
    # '>> Processing file 'res/SingleModuleFile.jl'...'
    cd("res") do
        @testset for check in all_checks
            testfiles = get_test_files(basename(check))
            @testset for testfile in testfiles
                valfile = splitext(testfile)[1] * ".val"

                if !isfile(valfile)
                    throw("Missing .val file: $valfile")
                end
                checkname = camel_to_kebab(splitext(basename(check))[1])
                expected::String = normalize(read(valfile, String))
                args = ["--enable", checkname, "--", testfile]
                result = IOCapture.capture() do
                    JuliaCheck.main(args)
                end
                actual = normalize(result.output)
                actualfile::String = valfile * ".actual"
                if actual == expected
                    if isfile(actualfile)
                        rm(actualfile)
                    end
                else
                    write(actualfile, actual)
                end
                @test actual == expected
            end
        end
    end
end

@testitem "JuliaCheck self" begin
    import IOCapture
    isjuliafile = f -> endswith(f, ".jl")
    files = collect(Iterators.flatten(map(
        dir -> filter(isjuliafile, readdir(joinpath(dirname(@__DIR__), dir), join=true)),
        ["checks", "src", joinpath("src", "printers")]
    )))

    args = ["--"]
    for file in files
        push!(args, file)
    end

    @test length(files) >= 1
    result = IOCapture.capture() do
        JuliaCheck.main(args)
    end
    out_file = joinpath(@__DIR__, "JuliaCheck-self.out")
    write(out_file, result.output)
    println("Finished analyzing $(length(files)) files. Wrote result to $out_file.")
end
