#=
This test is separate from the goldenfile tests because the rule does nothing without an
option, and because it uses in-code strings as input, to insert non-standard line endings
and a byte order mark without Git or an editor converting them.
=#
@testitem "MissingCopyrightNotice.jl" begin
    import IOCapture
    using .JuliaCheck.Analysis
    using JuliaSyntax: SourceFile
    using .JuliaCheck.Analysis.MissingCopyrightNotice: Check

    function violations(text; options...)
        source = SourceFile(text; filename="test_file.jl")
        return Analysis.run_analysis(source, Analysis.AbstractCheck[Check(; options...)])
    end
    positions(text; options...) = [v.linepos for v in violations(text; options...)]
    messages(text; options...) = [v.msg for v in violations(text; options...)]

    OWNER = "Foobar Systems B.V."
    NOTICE = "#=" * "-"^70 * "\n|\n|    Copyright (c) 2025, $OWNER\n|\n|" * "-"^69 * "=#\n"

    @testset "the rule has the id, severity and synopsis of the ticket" begin
        @test Analysis.id(Check()) == "missing-copyright-notice"
        @test Analysis.severity(Check()) == 2
        @test Analysis.synopsis(Check()) == "Missing copyright notice"
        @test Analysis.options(Check) == (company=String, company_file=String)
    end

    @testset "without a company name nothing is reported" begin
        @test isempty(violations("x = 1\n"))
        @test isempty(violations("# Copyright (c) 2025, Somebody Else\nx = 1\n"))
        @test isempty(violations(""))
    end

    @testset "a notice in a block comment is accepted" begin
        @test isempty(violations(NOTICE * "\nmodule A\nend\n"; company=OWNER))
        range = "Copyright (c) 2022-2024 $OWNER"
        text = "#=---\n|  $range\n|---=#\nx = 1\n"
        @test isempty(violations(text; company=OWNER))
    end

    @testset "other ways to write a notice" begin
        for header in (
            "# Copyright 2025 $OWNER\n",
            "# (c) $OWNER\n",
            "# (C) 2025 $OWNER\n",
            "# © 2025 $OWNER\n",
            "# COPYRIGHT $OWNER\n",
            "# Copyright (c) 2025, $(uppercase(OWNER))\n",
            "# Copyright (c) 2025, $(lowercase(OWNER))\n",
            "# Copyright (c) $OWNER\n",  # The year is not needed.
            "#=\nCopyright\n$OWNER\n=#\n",
            # A notice over more than one comment, and more comments around it.
            "# Copyright (c) 2025\n# $OWNER\n",
            "# File: x.jl\n\n# Copyright (c) 2025, $OWNER\n\n# Description\n",
            "#!/usr/bin/env julia\n# Copyright (c) 2025, $OWNER\n",
        )
            @test isempty(violations(header * "x = 1\n"; company=OWNER))
            @test isempty(violations(header; company=OWNER))
        end
    end

    @testset "the owner is part of the text" begin
        @test isempty(violations("# Copyright 2025 $OWNER and others\nx = 1\n"; company="Foobar"))
        @test isempty(violations("# Copyright 2025 Foobar Systems B.V.\nx = 1\n"; company="foobar"))
    end

    @testset "no comment at the start" begin
        text = "module A\nend\n"
        @test positions(text; company=OWNER) == [(1, 1)]
        @test messages(text; company=OWNER) ==
            ["The file does not start with a comment, so it has no copyright notice."]
        # The report is on the first code, also after empty lines and with an indentation.
        @test positions("\n\n  x = 1\n"; company=OWNER) == [(3, 3)]
        # A docstring is not a comment: the notice has to come before it.
        @test positions("\"\"\"Doc\"\"\"\nf() = 1\n"; company=OWNER) == [(1, 1)]
        # A notice after the code is too late.
        @test positions("x = 1\n# Copyright (c) 2025, $OWNER\n"; company=OWNER) == [(1, 1)]
        @test positions("module A\nend\n# Copyright (c) 2025, $OWNER\n"; company=OWNER) == [(1, 1)]
    end

    @testset "comments without a copyright notice" begin
        text = "# A file about x.\n\n# More.\nx = 1\n"
        @test positions(text; company=OWNER) == [(1, 1)]
        @test messages(text; company=OWNER) == [
            "The comments at the start of the file have no copyright notice: it needs " *
            "'©', '(C)' or 'Copyright', and one owner out of '$OWNER'."
        ]
        # Indented comments are reported where they start.
        @test positions("  # no notice\nx = 1\n"; company=OWNER) == [(1, 3)]
    end

    @testset "a notice for another owner" begin
        text = "# Some header\n# Copyright (c) 2025, Somebody Else\nx = 1\n"
        @test positions(text; company=OWNER) == [(2, 1)]
        @test messages(text; company=OWNER) ==
            ["The copyright notice does not name its owner: it needs '$OWNER'."]
        # The owner with no notice does not make a notice.
        text = "# Written for $OWNER\nx = 1\n"
        @test messages(text; company=OWNER) == [
            "The comments at the start of the file have no copyright notice: it needs " *
            "'©', '(C)' or 'Copyright', and one owner out of '$OWNER'."
        ]
        # A part of the name is not the name.
        @test length(violations("# Copyright 2025 Foobar\nx = 1\n"; company=OWNER)) == 1
    end

    @testset "a file that has only white space is not reported" begin
        for text in ("", "\n", "\n\n  \n", "\r\n", "  ")
            @test isempty(violations(text; company=OWNER))
        end
    end

    @testset "line terminators and a byte order mark" begin
        for eol in ("\n", "\r\n")
            text = replace("# Copyright (c) 2025, $OWNER\nx = 1\n", "\n" => eol)
            @test isempty(violations(text; company=OWNER))
            text = replace("\n# no notice\nx = 1\n", "\n" => eol)
            @test positions(text; company=OWNER) == [(2, 1)]
        end
        mark = string(Char(0xFEFF))
        @test isempty(violations(mark * "# Copyright (c) 2025, $OWNER\nx = 1\n"; company=OWNER))
        @test length(violations(mark * "x = 1\n"; company=OWNER)) == 1
    end

    @testset "multi-byte characters around the notice" begin
        text = "# Ünïcödé 日本語 🙂\n# Copyright (c) 2025, $OWNER\nx = 1\n"
        @test isempty(violations(text; company=OWNER))
        text = "# Ünïcödé 日本語 🙂\nx = 1\n"
        violation = only(violations(text; company=OWNER))
        @test violation.linepos == (1, 1)
        @test text[violation.bufferrange] == "# Ünïcödé 日本語 🙂"
        @test isempty(violations("# © 2025, Ünïcödé B.V.\n"; company="ünïcödé b.v."))
    end

    @testset "the violation covers the line, without its terminator" begin
        text = "  # no notice   \r\nx = 1\n"
        violation = only(violations(text; company=OWNER))
        @test violation.linepos == (1, 3)
        @test text[violation.bufferrange] == "# no notice"
        text = "\n\nx = 1  \n"
        violation = only(violations(text; company=OWNER))
        @test violation.linepos == (3, 1)
        @test text[violation.bufferrange] == "x = 1"
    end

    @testset "company names from the option and from a file" begin
        mktempdir() do dir
            file = joinpath(dir, "owners.txt")
            write(file, "\n  ACME Inc.  \r\n\nFoobar Holding N.V.\n")
            both = (company=OWNER, company_file=file)
            @test Check(; both...).owners == [OWNER, "ACME Inc.", "Foobar Holding N.V."]
            for owner in (OWNER, "ACME Inc.", "Foobar Holding N.V.")
                text = "# Copyright (c) 2025, $owner\nx = 1\n"
                @test isempty(violations(text; both...))
            end
            # Each one alone.
            @test isempty(violations("# Copyright 2025 ACME Inc.\n"; company_file=file))
            @test length(violations("# Copyright 2025 $OWNER\n"; company_file=file)) == 1
            @test isempty(violations("# Copyright 2025 $OWNER\n"; company=OWNER))
            @test length(violations("# Copyright 2025 ACME Inc.\n"; company=OWNER)) == 1
            # The same name twice counts once in the message.
            write(file, "$OWNER\n$OWNER\n")
            @test Check(; both...).owners == [OWNER]
            # The messages list the names.
            write(file, "ACME Inc.\nFoobar Holding N.V.\n")
            text = "# no notice\n"
            @test occursin("one owner out of '$OWNER', 'ACME Inc.' or 'Foobar Holding N.V.'.",
                only(messages(text; both...)))
            @test occursin("it needs 'ACME Inc.' or 'Foobar Holding N.V.'.",
                only(messages("# Copyright\n"; company_file=file)))
        end
    end

    @testset "options that cannot be used" begin
        @test_throws "company must not be blank" Check(; company="  ")
        mktempdir() do dir
            @test_throws "is not a file" Check(; company_file=joinpath(dir, "none.txt"))
            @test_throws "is not a file" Check(; company_file=dir)
            empty_file = joinpath(dir, "empty.txt")
            write(empty_file, "\n  \n\r\n")
            @test_throws "has no company names" Check(; company_file=empty_file)
            # An empty file is an error even when a name is given too.
            @test_throws "has no company names" Check(; company=OWNER, company_file=empty_file)
        end
    end

    @testset "on the command line" begin
        run_main(args) = IOCapture.capture(() -> JuliaCheck.main(args))
        rule = "missing-copyright-notice"
        "The names of the files that the rule reports in `output`, sorted."
        function reported_files(output)
            blocks = filter(b -> occursin("Rule: $rule.", b), split(output, "\n\n"))
            return sort!([match(r"([^/\\]+\.jl)\(\d+, \d+\):", b)[1] for b in blocks])
        end
        mktempdir() do dir
            owned = joinpath(dir, "owned.jl")
            write(owned, "# Copyright (c) 2025, $OWNER\nx = 1\n")
            other = joinpath(dir, "other.jl")
            write(other, "# Copyright (c) 2025, ACME Inc.\nx = 1\n")
            bare = joinpath(dir, "bare.jl")
            write(bare, "x = 1\n")
            names = joinpath(dir, "owners.txt")
            write(names, "ACME Inc.\nFoobar Holding N.V.\n")
            files = [owned, other, bare]

            # No option: the rule is silent, also when it is the only one that runs.
            output = run_main(["--enable", rule, "--", files...]).output
            @test isempty(reported_files(output))

            # A name.
            output = run_main(["--enable", "$rule:company=$OWNER", "--", files...]).output
            @test reported_files(output) == ["bare.jl", "other.jl"]
            @test occursin("does not name its owner: it needs '$OWNER'.", output)
            @test occursin("does not start with a comment", output)

            # A file.
            output = run_main(["--enable", "$rule:company_file=$names", "--", files...]).output
            @test reported_files(output) == ["bare.jl", "owned.jl"]

            # Both, set with `--option`, which keeps the other rules.
            args = ["--option", "$rule:company=$OWNER,company_file=$names", "--", files...]
            output = run_main(args).output
            @test reported_files(output) == ["bare.jl"]

            # A wrong setting is found before a file is read.
            for (setting, message) in (
                ("company_file=$(joinpath(dir, "none.txt"))", "is not a file"),
                ("company_file=$dir", "is not a file"),
                ("name=$OWNER", "has no option 'name'"),
            )
                result = IOCapture.capture(rethrow=Union{}) do
                    JuliaCheck.main(["--enable", "$rule:$setting", "--", owned])
                end
                @test result.error
                @test result.value isa ArgumentError
                @test occursin(message, result.value.msg)
            end
        end
    end
end
