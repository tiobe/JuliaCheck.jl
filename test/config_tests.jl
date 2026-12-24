using TestItems: @testitem

@testitem "Where the configuration file is" begin
    using JuliaCheck: ConfigFile
    using .ConfigFile: config_path

    mktempdir() do home
        mktempdir() do xdg
            none = Dict{String, String}()
            # Without a file there is none to read.
            @test config_path(nothing; env=none, home=home) === nothing

            in_home = joinpath(home, ".config", "juliacheck", "config.toml")
            in_xdg = joinpath(xdg, "juliacheck", "config.toml")
            for path in (in_home, in_xdg)
                mkpath(dirname(path))
                write(path, "")
            end
            set = Dict("XDG_CONFIG_HOME" => xdg)
            @test config_path(nothing; env=none, home=home) == in_home
            @test config_path(nothing; env=set, home=home) == in_xdg
            empty_xdg = Dict("XDG_CONFIG_HOME" => "")
            @test config_path(nothing; env=empty_xdg, home=home) == in_home
            # With `XDG_CONFIG_HOME` set, the home folder is not looked at.
            rm(in_xdg)
            @test config_path(nothing; env=set, home=home) === nothing

            # `--config` is taken as it is, and `--no-config` reads nothing.
            @test config_path("other.toml"; env=none, home=home) == "other.toml"
            @test config_path(nothing; no_config=true, env=none, home=home) === nothing
            @test_throws ArgumentError config_path("other.toml"; no_config=true)
        end
    end
end

@testitem "Reading a configuration file" begin
    using JuliaCheck: ConfigFile
    using .ConfigFile: read_config

    mktempdir() do dir
        path = joinpath(dir, "config.toml")
        function read_text(text)
            write(path, text)
            return read_config(path)
        end
        function message(text)
            try
                read_text(text)
                return ""
            catch exception
                exception isa ArgumentError ? exception.msg : rethrow()
            end
        end

        settings = read_text("")
        @test settings.path == path
        @test isempty(settings.enable) && isempty(settings.disable)
        @test isempty(settings.options)

        settings = read_text("""
            [rules]
            enable = ["a-rule"]
            disable = ["other-rule"]

            [options.a-rule]
            limit = 3
            name = "x"
            """)
        @test settings.enable == ["a-rule"]
        @test settings.disable == ["other-rule"]
        @test settings.options == Dict("a-rule" => Dict(:limit => 3, :name => "x"))
        # An editor may write a byte order mark.
        @test read_text("\ufeff[rules]\nenable = [\"a-rule\"]\n").enable == ["a-rule"]

        for (text, part) in (
            ("[option.a-rule]\nlimit = 3\n", "'option' is not known"),
            ("[rules]\nenabled = []\n", "'enabled' is not known in [rules]"),
            ("rules = 1\n", "'rules' must be a table"),
            ("options = 1\n", "'options' must be a table"),
            ("[options]\na-rule = 1\n", "'options.a-rule' must be a table"),
            ("[rules]\nenable = \"a-rule\"\n", "must be a list of rule ids"),
            ("[rules]\ndisable = [1]\n", "must be a list of rule ids"),
            ("[rules\n", "it is not TOML"),
            ("a = 1\na = 2\n", "it is not TOML"),
        )
            @test occursin(part, message(text))
            @test occursin("'$path'", message(text))
        end
        @test_throws ArgumentError read_config(joinpath(dir, "missing.toml"))
        @test_throws ArgumentError read_config(dir)
    end
end

@testitem "The rules and options of a configuration file and the command line" begin
    using JuliaCheck: Analysis, RuleOptions
    using .RuleOptions: combine_rules, select_rules, file_settings, layer_settings

    all_ids = ["a", "b", "c"]
    none = String[]
    @test select_rules(all_ids, none, none) == all_ids
    @test select_rules(all_ids, none, ["b"]) == ["a", "c"]
    @test select_rules(all_ids, ["c", "a"], none) == ["a", "c"]
    @test select_rules(all_ids, ["c", "a"], ["b"]) == ["a", "c"]
    @test select_rules(all_ids, ["c", "a"], ["a"]) == ["c"]
    @test select_rules(all_ids, ["a"], ["a"]) == none

    # Arguments: command line enable and disable, file enable and disable.
    @test combine_rules(none, none, ["a"], ["b"]) == (["a"], ["b"])
    @test combine_rules(["c"], none, ["a"], ["b"]) == (["c"], ["b"])
    @test combine_rules(["b"], none, ["a"], ["b", "c"]) == (["b"], ["c"])
    @test combine_rules(none, ["a"], ["a"], ["b"]) == (["a"], ["b", "a"])
    @test combine_rules(["a"], ["a"], none, none) == (["a"], ["a"])

    line_length = Analysis.LineLengthLimit.Check
    path = joinpath(pwd(), "config.toml")
    settings = file_settings(line_length, Dict{Symbol, Any}(:max_line_length => 100), path)
    @test settings == Dict{Symbol, Any}(:max_line_length => 100)
    for value in ("100", 1.5, 100.0, true, [100])
        values = Dict{Symbol, Any}(:max_line_length => value)
        error = try
            file_settings(line_length, values, path)
        catch exception
            exception
        end
        @test error isa ArgumentError
        @test occursin(path, error.msg)
        @test occursin("'max_line_length' of rule 'line-length-limit'", error.msg)
    end
    @test_throws ArgumentError file_settings(
        line_length, Dict{Symbol, Any}(:max_length => 1), path)

    # The types that no rule has an option of yet.
    typed = RuleOptions._typed
    @test typed(Bool, true) === true
    @test typed(Bool, 1) === nothing
    @test typed(Int8, 300) === nothing
    @test typed(Float64, 2) === 2.0
    @test typed(Float64, Inf) === nothing
    @test typed(Float64, true) === nothing
    @test typed(String, 1) === nothing
    # A list is a TOML array of text.
    @test typed(Vector{String}, Any["a", "B.c"])::Vector{String} == ["a", "B.c"]
    @test typed(Vector{String}, Any[]) == String[]
    @test typed(Vector{String}, Any["a", 1]) === nothing
    @test typed(Vector{String}, "a+b") === nothing

    # A path is relative to the folder of the file, and an empty one is no path.
    copyright = Analysis.MissingCopyrightNotice.Check
    company_file(value) = file_settings(
        copyright, Dict{Symbol, Any}(:company_file => value), path)[:company_file]
    @test company_file("owners.txt") == joinpath(pwd(), "owners.txt")
    absolute = abspath("elsewhere", "owners.txt")
    @test company_file(absolute) == absolute
    @test company_file("") == ""

    below = Dict{Symbol, Any}(:a => 1, :b => 2)
    above = Dict{Symbol, Any}(:b => 3)
    @test layer_settings(below, above) == Dict{Symbol, Any}(:a => 1, :b => 3)
    @test below[:b] == 2
end

@testitem "The path options of a check are options that are text" begin
    using JuliaCheck: Analysis
    using InteractiveUtils: subtypes

    for type in subtypes(Analysis.AbstractCheck), name in Analysis.path_options(type)
        @test Analysis.options(type)[name] == String
    end
end

@testitem "The configuration file on the command line" begin
    import IOCapture

    function run_main(args)
        return IOCapture.capture(rethrow=Union{}) do
            JuliaCheck.main(args)
        end
    end

    length_rule = "line-length-limit"
    nesting = "limit-nesting-of-open-and-close-characters"
    mktempdir() do dir
        file = joinpath(dir, "long_lines.jl")
        # A line of 30 characters, then a nest of 4 pairs.
        write(file, "# " * "a"^28 * "\nx = f(g(h(i(1))))\n")
        config = joinpath(dir, "config.toml")
        function run_with(text, arguments...)
            write(config, text)
            return run_main([file, "--config", config, arguments...])
        end
        ran(result, rule) = occursin("Rule: $rule.", result.output)

        text = """
            [rules]
            enable = ["$length_rule", "$nesting"]
            disable = ["$nesting"]

            [options.$length_rule]
            max_line_length = 20
            """
        result = run_with(text)
        @test !result.error
        @test occursin("the limit is 20.", result.output)
        @test !ran(result, nesting)
        @test occursin("both enabled and disabled", result.output)

        # `--enable` replaces the list of the file, and runs what the file disables.
        result = run_with(text, "--enable", nesting)
        @test ran(result, nesting)
        @test !ran(result, length_rule)
        result = run_with(text, "--disable", length_rule)
        @test !ran(result, length_rule)
        result = run_with(text, "--option", "$length_rule:max_line_length=25")
        @test occursin("the limit is 25.", result.output)

        # A rule of the command line is left out without a configuration file as well.
        result = run_main([file, "--no-config", "--disable", length_rule])
        @test !ran(result, length_rule)
        @test ran(result, nesting)

        # The file can have options of a rule that does not run.
        result = run_with("[options.$nesting]\nmax_nesting = 2\n",
                          "--enable", length_rule)
        @test !result.error

        # A file of owners next to the configuration file.
        write(joinpath(dir, "owners.txt"), "Foobar Systems B.V.\n")
        rule = "missing-copyright-notice"
        owners = "[options.$rule]\ncompany_file = \"owners.txt\"\n"
        result = run_with(owners, "--enable", rule)
        @test occursin("Foobar Systems B.V.", result.output)

        for (contents, arguments, part) in (
            ("[rules]\ndisable = [\"no-such-rule\"]\n", (), "Unknown rules"),
            ("[options.no-such-rule]\n", (), "Unknown rules"),
            ("[options.$nesting]\nmax_depth = 2\n", ("--enable", length_rule),
                "has no option 'max_depth'"),
            ("[options.$length_rule]\nmax_line_length = 0\n", (), "must be 1 or more"),
            ("", ("--no-config",), "cannot be given together"),
            ("", ("--disable", "no-such-rule"), "Unknown rules: 'no-such-rule'."),
        )
            result = run_with(contents, arguments...)
            @test result.error
            @test occursin(part, result.value.msg)
            @test !occursin("Processing file", result.output)
        end
        result = run_main([file, "--config", joinpath(dir, "missing.toml")])
        @test result.value isa ArgumentError

        # The file of the configuration folder is read without `--config`.
        folder = mkpath(joinpath(dir, "juliacheck"))
        write(joinpath(folder, "config.toml"), "[rules]\nenable = [\"$nesting\"]\n")
        withenv("XDG_CONFIG_HOME" => dir) do
            result = run_main([file])
            @test ran(result, nesting)
            @test !ran(result, length_rule)
        end
    end
end

@testitem "The example configuration file lists every rule" begin
    using JuliaCheck: Analysis
    using InteractiveUtils: subtypes
    import TOML

    path = joinpath(pkgdir(JuliaCheck), "docs", "juliacheck.example.toml")
    # A checkout on Windows may end the lines with `\r\n`.
    text = replace(read(path, String), "\r\n" => "\n")
    all_ids = sort!([Analysis.id(type()) for type in subtypes(Analysis.AbstractCheck)])

    # The lines of the list of `enable`, each a rule that is commented out. A new rule has
    # to be added there, in alphabetical order.
    block = match(r"^enable = \[\n(.*?)^\]$"ms, text)
    @test !isnothing(block)
    lines = split(block[1], '\n'; keepempty=false)
    @test lines == ["    # \"$rule\"," for rule in all_ids]

    # Without the comment marks the list is still TOML.
    uncommented = replace(text, r"^    # (?=\")"m => "    ")
    @test TOML.parse(uncommented)["rules"]["enable"] == all_ids
end

@testitem "The example configuration file is right" begin
    using JuliaCheck: Analysis, ConfigFile, RuleOptions
    using InteractiveUtils: subtypes

    path = joinpath(pkgdir(JuliaCheck), "docs", "juliacheck.example.toml")

    # Copied as it is, it changes nothing.
    config = ConfigFile.read_config(path)
    @test isempty(config.enable) && isempty(config.disable)
    @test all(isempty, values(config.options))

    # With every line that is commented out in use, it is still right.
    checks = Dict(Analysis.id(type()) => type for type in subtypes(Analysis.AbstractCheck))
    mktempdir() do dir
        uncommented = joinpath(dir, "config.toml")
        text = replace(read(path, String), r"^( *)# (?=\"|[a-z_]+ = )"m => s"\1")
        write(uncommented, text)
        write(joinpath(dir, "owners.txt"), "Foobar Systems B.V.\n")
        config = ConfigFile.read_config(uncommented)
        @test !isempty(config.disable)
        @test all(rule -> haskey(checks, rule), union(config.enable, config.disable))
        @test all(!isempty, values(config.options))
        for (rule, options) in config.options
            settings = RuleOptions.file_settings(checks[rule], options, uncommented)
            @test RuleOptions.create_check(checks[rule], settings) isa Analysis.AbstractCheck
        end
    end
end
