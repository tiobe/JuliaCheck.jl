using TestItems: @testitem

@testitem "The arguments of --enable" begin
    using JuliaCheck: RuleOptions
    using .RuleOptions: parse_rule_arguments

    # A rule alone has no setting, and the order does not matter.
    @test parse_rule_arguments(String[]) == Dict{String, Dict{Symbol, String}}()
    @test parse_rule_arguments(["a-rule", "other-rule"]) ==
        Dict("a-rule" => Dict{Symbol, String}(), "other-rule" => Dict{Symbol, String}())

    # A setting is `rule-id:option=value`, and a rule can have more than one.
    @test parse_rule_arguments(["a-rule:limit=3"]) == Dict("a-rule" => Dict(:limit => "3"))
    parsed = parse_rule_arguments(["a-rule:limit=3", "other-rule", "a-rule:name=x"])
    @test parsed == Dict(
        "a-rule" => Dict(:limit => "3", :name => "x"),
        "other-rule" => Dict{Symbol, String}(),
    )
    # A rule that is given with and without a setting is one rule.
    @test parse_rule_arguments(["a-rule", "a-rule:limit=3"]) ==
        Dict("a-rule" => Dict(:limit => "3"))

    # The value is everything after the first `=`, and may be empty or have a `:` in it.
    @test parse_rule_arguments(["a-rule:name=a=b"])["a-rule"][:name] == "a=b"
    @test parse_rule_arguments(["a-rule:name=a:b"])["a-rule"][:name] == "a:b"
    @test parse_rule_arguments(["a-rule:name="])["a-rule"][:name] == ""
    @test parse_rule_arguments(["a-rule:name=é"])["a-rule"][:name] == "é"
    @test parse_rule_arguments(["é-rule:x=é"])["é-rule"][:x] == "é"

    # Settings of a rule are separated by commas, in one argument or in more than one.
    @test parse_rule_arguments(["a-rule:limit=3,name=x"]) ==
        Dict("a-rule" => Dict(:limit => "3", :name => "x"))
    parsed = parse_rule_arguments(
        ["a-rule:limit=3,name=x", "other-rule:size=1", "a-rule:more=y"])
    @test parsed == Dict(
        "a-rule" => Dict(:limit => "3", :name => "x", :more => "y"),
        "other-rule" => Dict(:size => "1"),
    )
    # A comma ends the value, and a value may be empty, or have `=` and `:` in it.
    @test parse_rule_arguments(["a-rule:name=a=b,other=c:d,third="]) ==
        Dict("a-rule" => Dict(:name => "a=b", :other => "c:d", :third => ""))
    @test parse_rule_arguments(["a-rule:name=é,other=ü"])["a-rule"][:other] == "ü"

    # What is not a rule or a setting of a rule.
    for argument in ("a-rule:", "a-rule:limit", ":limit=3", "a-rule:=3", ":",
                     "a-rule:limit=3,", "a-rule:,limit=3", "a-rule:limit=3,,name=x",
                     "a-rule:limit=3,name", "a-rule:limit=3,=x")
        @test_throws ArgumentError parse_rule_arguments([argument])
    end
    # Only a comma separates settings: this is one setting, with a space in its value.
    @test parse_rule_arguments(["a-rule:limit=3 name=x"]) ==
        Dict("a-rule" => Dict(:limit => "3 name=x"))
    @test_throws ArgumentError parse_rule_arguments(["a-rule:limit=3,limit=4"])
    @test_throws ArgumentError parse_rule_arguments(["a-rule:limit=3", "a-rule:limit=4"])
    error = try
        parse_rule_arguments(["a-rule:limit"])
    catch exception
        exception
    end
    @test occursin("'a-rule:limit'", error.msg)
    @test occursin("rule-id:option=value", error.msg)
end

@testitem "The arguments of --option" begin
    using JuliaCheck: RuleOptions
    using .RuleOptions: parse_option_arguments, merge_settings

    # The same syntax as `--enable`, but each argument has to give a setting: `--option`
    # does not enable a rule.
    @test parse_option_arguments(String[]) == Dict{String, Dict{Symbol, String}}()
    @test parse_option_arguments(["a-rule:limit=3"]) ==
        Dict("a-rule" => Dict(:limit => "3"))
    @test parse_option_arguments(["a-rule:limit=3,name=x", "other-rule:size=1"]) == Dict(
        "a-rule" => Dict(:limit => "3", :name => "x"),
        "other-rule" => Dict(:size => "1"),
    )
    for argument in ("a-rule", "a-rule:", "a-rule:limit", ":limit=3", "a-rule:limit=3,")
        error = try
            parse_option_arguments([argument])
        catch exception
            exception
        end
        @test error isa ArgumentError
        @test occursin("'$argument'", error.msg)
        @test occursin("rule-id:option=value", error.msg)
    end
    @test_throws ArgumentError parse_option_arguments(["a-rule:limit=3", "a-rule:limit=4"])

    # The settings of both flags are the settings of the rules.
    enabled = Dict("a-rule" => Dict(:limit => "3"), "other-rule" => Dict{Symbol, String}())
    extra = Dict("a-rule" => Dict(:name => "x"), "other-rule" => Dict(:size => "1"))
    @test merge_settings(enabled, extra) == Dict(
        "a-rule" => Dict(:limit => "3", :name => "x"),
        "other-rule" => Dict(:size => "1"),
    )
    # The arguments are not changed.
    @test enabled["a-rule"] == Dict(:limit => "3")
    # When no rule is enabled, every rule is, and any can have settings.
    none = Dict{String, Dict{Symbol, String}}()
    @test merge_settings(none, extra) == extra
    @test merge_settings(enabled, none) == enabled
    @test merge_settings(none, none) == none

    # An option given in both is given twice, even with the same value.
    for value in ("3", "4")
        error = try
            merge_settings(enabled, Dict("a-rule" => Dict(:limit => value)))
        catch exception
            exception
        end
        @test error isa ArgumentError
        @test occursin("Option 'limit' of rule 'a-rule' is given more than once", error.msg)
    end
    # The settings of a rule that is not enabled.
    error = try
        merge_settings(enabled, Dict("third-rule" => Dict(:size => "1")))
    catch exception
        exception
    end
    @test error isa ArgumentError
    @test occursin("'third-rule'", error.msg)
    @test occursin("--enable", error.msg)

    # When more than one thing is wrong, the error is about the first in alphabetical order,
    # whatever the order in which the dictionaries were filled, and not about the one that
    # the hash of the name gives.
    message(call) = try
        call()
        ""
    catch exception
        exception isa ArgumentError ? exception.msg : rethrow()
    end
    rules = ["rule-$letter" for letter in 'a':'l']
    orders = (rules, reverse(rules), circshift(rules, 5), circshift(reverse(rules), 3))
    for order in orders
        # Many rules that are not enabled.
        not_enabled = Dict(rule => Dict(:size => "1") for rule in order)
        @test occursin("'rule-a'", message(() -> merge_settings(enabled, not_enabled)))
        # Many options of rules that are enabled, all of them given twice.
        enabled_all = Dict(rule => Dict(:limit => "3", :name => "x") for rule in order)
        repeated = Dict(rule => Dict(:name => "y", :limit => "4") for rule in order)
        @test message(() -> merge_settings(enabled_all, repeated)) ==
            "Option 'limit' of rule 'rule-a' is given more than once."
    end
    # The options of one rule, all of them given twice: the error is about the first.
    for names in (["a", "b", "c", "d", "e", "f"], ["f", "e", "d", "c", "b", "a"])
        enabled_names = Dict("a-rule" => Dict(Symbol(name) => "1" for name in names))
        repeated = Dict("a-rule" => Dict(Symbol(name) => "2" for name in names))
        @test message(() -> merge_settings(enabled_names, repeated)) ==
            "Option 'a' of rule 'a-rule' is given more than once."
    end
end

@testitem "The settings of a rule" begin
    using JuliaCheck: Analysis, RuleOptions
    using .RuleOptions: rule_settings, create_check

    line_length = Analysis.LineLengthLimit.Check

    # The text of a setting becomes the type of the option, and is not changed otherwise.
    settings = rule_settings(line_length, Dict(:max_line_length => "100"))
    @test settings == Dict{Symbol, Any}(:max_line_length => 100)
    @test settings[:max_line_length] isa Int
    @test rule_settings(line_length, Dict{Symbol, String}()) == Dict{Symbol, Any}()

    # The check is created with them, and with the defaults for the others.
    @test create_check(line_length, settings).max_line_length == 100
    @test create_check(line_length, Dict{Symbol, Any}()).max_line_length == 92

    # An option that the rule does not have, with the options that it has.
    error = try
        rule_settings(line_length, Dict(:max_length => "100"))
    catch exception
        exception
    end
    @test error isa ArgumentError
    @test occursin("'line-length-limit'", error.msg)
    @test occursin("'max_length'", error.msg)
    @test occursin("max_line_length", error.msg)

    # A rule that has no options at all.
    error = try
        rule_settings(Analysis.ModuleNameCasing.Check, Dict(:limit => "1"))
    catch exception
        exception
    end
    @test error isa ArgumentError
    @test occursin("has no options", error.msg)

    # More than one wrong setting: the error is about the first in alphabetical order, and
    # not about the one that the hash of the name gives.
    message(settings) = try
        rule_settings(line_length, settings)
        ""
    catch exception
        exception isa ArgumentError ? exception.msg : rethrow()
    end
    unknown_names = [Symbol("unknown_", letter) for letter in 'a':'l']
    for order in (unknown_names, reverse(unknown_names), circshift(unknown_names, 5))
        text = message(Dict(name => "1" for name in order))
        @test occursin("no option 'unknown_a'", text)
    end
    # An unknown option and a value that is wrong: the one that is first by name.
    error = message(Dict(:aaa_unknown => "1", :max_line_length => "many"))
    @test occursin("no option 'aaa_unknown'", error)
    error = message(Dict(:zzz_unknown => "1", :max_line_length => "many"))
    @test occursin("'max_line_length' of rule 'line-length-limit' needs a value", error)

    # A value that is not of the type of the option.
    for value in ("many", "", "1.5", "1e2", "10x", "1,000", " 10", "10 ", "10\n", "0x10",
                  "0b11", "1_000", "+", "--5", "+-5", "٣", "9999999999999999999999")
        failure = try
            rule_settings(line_length, Dict(:max_line_length => value))
        catch exception
            exception
        end
        @test failure isa ArgumentError
        @test occursin("Int", failure.msg)
        @test occursin("'$value'", failure.msg)
    end

    # A whole number is a sign that may be left out and decimal digits, and nothing else.
    for (value, number) in (("100", 100), ("+5", 5), ("-3", -3), ("007", 7), ("0", 0))
        converted = rule_settings(line_length, Dict(:max_line_length => value))
        @test converted[:max_line_length] === number
    end

    # A value that the check does not accept.
    settings = rule_settings(line_length, Dict(:max_line_length => "0"))
    @test_throws ArgumentError create_check(line_length, settings)
end

@testitem "Option types" begin
    using JuliaCheck: RuleOptions
    using .RuleOptions: _convert

    # The types that a setting can give. A check of a type for each of them is not defined
    # here: every run of JuliaCheck without `--enable` would find it.
    @test _convert(Int, "-3", "a-rule", :count) === -3
    @test _convert(Int8, "12", "a-rule", :count) === Int8(12)
    @test _convert(Float64, "2.5", "a-rule", :ratio) === 2.5
    @test _convert(Float64, "3", "a-rule", :ratio) === 3.0
    for (value, number) in (("-1e3", -1000.0), (".5", 0.5), ("5.", 5.0), ("+2.5E-1", 0.25))
        @test _convert(Float64, value, "a-rule", :ratio) === number
    end
    @test _convert(Bool, "true", "a-rule", :strict) === true
    @test _convert(Bool, "false", "a-rule", :strict) === false
    @test _convert(String, "a b", "a-rule", :label) == "a b"
    @test _convert(String, "", "a-rule", :label) == ""
    for (value, items) in (("a", ["a"]), ("a+B.c+d!", ["a", "B.c", "d!"]),
                           ("", String[]))
        @test _convert(Vector{String}, value, "a-rule", :names) == items
    end

    for (type, value) in ((Int, "2.5"), (Int8, "300"), (Float64, "a lot"), (Bool, "yes"),
                          (Bool, "True"), (Bool, ""), (Int, " 1"), (Int, "0x10"),
                          (Float64, " 2.5"), (Float64, "2.5 "), (Float64, "Inf"),
                          (Float64, "NaN"), (Float64, "-Inf"), (Float64, "0x1p3"),
                          (Float64, "1e"), (Float64, "."), (Float64, "1,5"),
                          (Float64, "1_0"), (Float64, "2.5\n"))
        error = try
            _convert(type, value, "a-rule", :option)
        catch exception
            exception
        end
        @test error isa ArgumentError
        @test occursin("'option' of rule 'a-rule'", error.msg)
    end

    for value in ("+", "a+", "+a", "a++b", "a+ b", " a", "a +b")
        @test_throws "'names' of rule 'a-rule' needs a list" _convert(
            Vector{String}, value, "a-rule", :names)
    end

    # A type that a setting cannot give.
    error = try
        _convert(Vector{Int}, "1,2", "a-rule", :other)
    catch exception
        exception
    end
    @test error isa ArgumentError
    @test occursin("Vector{Int64}", error.msg)
end

@testitem "The options of a check are its fields and its keywords" begin
    using JuliaCheck: Analysis
    using InteractiveUtils: subtypes

    # What `Analysis.options` documents, for every check that has options: the name is a
    # field of the check and a keyword of its constructor, and the type is the type of the
    # field. The constructor with the value of the field gives the same check.
    with_options = [type for type in subtypes(Analysis.AbstractCheck)
                    if !isempty(Analysis.options(type))]
    @test length(with_options) >= 3
    for type in with_options, (name, option_type) in pairs(Analysis.options(type))
        @test hasfield(type, name)
        @test fieldtype(type, name) == option_type
        default = getfield(type(), name)
        @test getfield(type(; name => default), name) == default
    end
end

@testitem "Options on the command line" begin
    import IOCapture
    using JuliaCheck: Analysis

    "The output of `JuliaCheck.main` with the arguments `args`."
    function run_main(args)
        return IOCapture.capture() do
            JuliaCheck.main(["--no-config"; args])
        end
    end

    mktempdir() do dir
        file = joinpath(dir, "long_lines.jl")
        # A line of 30 characters, and one of 120, then a nest of 4 pairs.
        write(file, "# " * "a"^28 * "\n# " * "b"^118 * "\nx = f(g(h(i(1))))\n")

        # Without a setting the defaults apply.
        output = run_main(["--enable", "line-length-limit", "--", file]).output
        @test occursin("Line is 120 characters long, the limit is 92.", output)
        @test !occursin("Line is 30", output)

        # A setting changes the limit, for every file.
        other = joinpath(dir, "other.jl")
        write(other, "# " * "c"^38 * "\n")
        args = ["--enable", "line-length-limit:max_line_length=20", "--", file, other]
        output = run_main(args).output
        @test occursin("Line is 30 characters long, the limit is 20.", output)
        @test occursin("Line is 120 characters long, the limit is 20.", output)
        @test occursin("Line is 40 characters long, the limit is 20.", output)
        @test occursin("contains 20 characters or less", output)

        args = ["--enable", "line-length-limit:max_line_length=100", "--", file, other]
        output = run_main(args).output
        @test occursin("Line is 120 characters long, the limit is 100.", output)
        @test !occursin("Line is 30", output)
        @test !occursin("Line is 40", output)

        # Rules with and without settings, in any order and more than once.
        nesting = "limit-nesting-of-open-and-close-characters"
        for rules in (
            [nesting * ":max_nesting=2", "line-length-limit"],
            ["line-length-limit", nesting * ":max_nesting=2"],
            ["line-length-limit", nesting, nesting * ":max_nesting=2"],
        )
            output = run_main(["--enable", rules..., "--", file]).output
            @test occursin("the limit is 92.", output)
            @test occursin("but the limit is 2.", output)
        end
        output = run_main(["--enable", "line-length-limit", nesting, "--", file]).output
        @test occursin("but the limit is 3.", output)
        @test occursin("nests 4 pairs", output)

        # An option that is the width of an indentation: the comment is the body of the
        # `if`, which is indented by two columns, one level deeper than the `end`.
        two = joinpath(dir, "two_columns.jl")
        write(two, "function f()\n  if a\n    # nothing to do\n  end\nend\n")
        rule = "indentation-level-of-comments"
        output = run_main(["--enable", rule, "--", two]).output
        @test occursin("Comment is indented 4 columns instead of 2 or 6.", output)
        output = run_main(["--enable", rule * ":body_indentation=2", "--", two]).output
        @test !occursin("Comment is indented", output)
        output = run_main(["--enable", rule * ":body_indentation=4", "--", two]).output
        @test occursin("Comment is indented 4 columns instead of 2 or 6.", output)
        output = IOCapture.capture(rethrow=Union{}) do
            JuliaCheck.main(
                ["--no-config", "--enable", rule * ":body_indentation=0", "--", two])
        end
        @test output.value isa ArgumentError
        @test occursin("body_indentation must be 1 or more", output.value.msg)

        # Without `--enable`, every rule runs with its defaults.
        output = run_main([file]).output
        @test occursin("Line is 120 characters long, the limit is 92.", output)

        # What is wrong is reported before any file is read.
        for (arguments, message) in (
            (["line-length-limit:max_line_length=many"], "needs a value of type Int"),
            (["line-length-limit:max_line_length=0"], "must be 1 or more"),
            (["line-length-limit:max_length=20"], "has no option 'max_length'"),
            (["module-name-casing:limit=2"], "has no options"),
            (["line-length-limit:max_line_length"], "rule-id:option=value"),
            (["line-length-limit:max_line_length=2", "line-length-limit:max_line_length=3"],
                "more than once"),
        )
            output = IOCapture.capture(rethrow=Union{}) do
                JuliaCheck.main(["--no-config", "--enable", arguments..., "--", file])
            end
            @test output.error
            @test output.value isa ArgumentError
            @test occursin(message, output.value.msg)
            @test !occursin("Processing file", output.output)
        end
        # A rule that does not exist is still an unknown rule, also with a setting.
        output = IOCapture.capture(rethrow=Union{}) do
            JuliaCheck.main(
                ["--no-config", "--enable", "no-such-rule:limit=2", "--", file])
        end
        @test output.error
        @test output.value isa ArgumentError
        @test occursin("Unknown rules: 'no-such-rule'.", output.value.msg)
        # What is not even a setting is a mistake of the syntax, whatever the rule is: the
        # arguments are read before the rules are looked up.
        output = IOCapture.capture(rethrow=Union{}) do
            JuliaCheck.main(
                ["--no-config", "--enable", "no-such-rule:bad", "--", file])
        end
        @test output.value isa ArgumentError
        @test occursin("rule-id:option=value", output.value.msg)
    end
end

@testitem "The --option flag and repeated flags on the command line" begin
    import IOCapture
    using JuliaCheck: Analysis

    "The result of `JuliaCheck.main` with the arguments `args`, an error is in `value`."
    function run_main(args)
        return IOCapture.capture(rethrow=Union{}) do
            JuliaCheck.main(["--no-config"; args])
        end
    end

    nesting = "limit-nesting-of-open-and-close-characters"
    mktempdir() do dir
        # A line of 30 characters, then a nest of 4 pairs.
        file = joinpath(dir, "long_lines.jl")
        write(file, "# " * "a"^28 * "\nx = f(g(h(i(1))))\n")

        # `--option` alone sets the option and every rule runs.
        output = run_main(["--option", "line-length-limit:max_line_length=20", "--", file])
        @test !output.error
        @test occursin("Line is 30 characters long, the limit is 20.", output.output)
        @test occursin("nests 4 pairs", output.output)
        @test occursin("Rule: global-non-const-variables-should-have-type-annotations",
                       output.output)

        # With `--enable` the rules that run are the ones that it lists: the same as the
        # settings in `--enable`.
        for args in (
            ["--enable", "line-length-limit:max_line_length=20", "--", file],
            ["--enable", "line-length-limit",
             "--option", "line-length-limit:max_line_length=20", "--", file],
            ["--option", "line-length-limit:max_line_length=20", "--enable",
             "line-length-limit", "--", file],
        )
            output = run_main(args)
            @test !output.error
            @test occursin("Line is 30 characters long, the limit is 20.", output.output)
            @test !occursin("nests 4 pairs", output.output)
            @test !occursin("global-non-const", output.output)
        end

        # A rule enabled alone does not get the settings of another, and one that is not
        # in `--option` has the defaults.
        args = ["--enable", "line-length-limit", nesting,
                "--option", nesting * ":max_nesting=2", "--", file]
        output = run_main(args).output
        @test occursin("but the limit is 2.", output)
        @test !occursin("Line is 30", output)

        # A flag can be given more than once, and takes more than one value.
        output = run_main(["--enable", "line-length-limit", "--enable", nesting,
                           "--option", "line-length-limit:max_line_length=20",
                           "--option", nesting * ":max_nesting=2", "--", file]).output
        @test occursin("Line is 30 characters long, the limit is 20.", output)
        @test occursin("but the limit is 2.", output)
        output = run_main(["--enable", "line-length-limit", nesting,
                           "--option", "line-length-limit:max_line_length=20",
                           nesting * ":max_nesting=2", "--", file]).output
        @test occursin("Line is 30 characters long, the limit is 20.", output)
        @test occursin("but the limit is 2.", output)
        # Not only the last `--enable` counts.
        output = run_main(["--enable", "line-length-limit:max_line_length=20",
                           "--enable", nesting, "--", file]).output
        @test occursin("Line is 30 characters long, the limit is 20.", output)
        @test occursin("but the limit is 3.", output)

        # The files can come before the flags, and then no `--` is needed: this is how the
        # README writes the calls.
        output = run_main([file, "--option", "line-length-limit:max_line_length=20"])
        @test !output.error
        @test occursin("Line is 30 characters long, the limit is 20.", output.output)
        @test occursin("nests 4 pairs", output.output)
        for args in (
            [file, "--enable", "line-length-limit:max_line_length=20"],
            [file, "--enable", "line-length-limit",
             "--option", "line-length-limit:max_line_length=20"],
            [file, "--option", "line-length-limit:max_line_length=20",
             "--enable", "line-length-limit"],
        )
            output = run_main(args)
            @test !output.error
            @test occursin("Line is 30 characters long, the limit is 20.", output.output)
            @test !occursin("nests 4 pairs", output.output)
        end
        output = run_main([file, "--enable", "line-length-limit", nesting,
                           "--option", nesting * ":max_nesting=2"]).output
        @test occursin("but the limit is 2.", output)
        # What is wrong is reported in the same way, before the file is read.
        output = run_main(
            [file, "--option", "line-length-limit:max_line_length=2,max_line_length=3"])
        @test output.error
        @test output.value isa ArgumentError
        @test occursin("more than once", output.value.msg)
        @test !occursin("Processing file", output.output)

        # What is wrong is reported before any file is read.
        for (arguments, message) in (
            (["--option", "line-length-limit"], "rule-id:option=value"),
            (["--option", "line-length-limit:"], "rule-id:option=value"),
            (["--option", "line-length-limit:max_line_length=many"],
                "needs a value of type Int"),
            (["--option", "line-length-limit:max_line_length=0"], "must be 1 or more"),
            (["--option", "line-length-limit:max_length=20"], "has no option 'max_length'"),
            (["--option", "module-name-casing:limit=2"], "has no options"),
            (["--option", "line-length-limit:max_line_length=2,max_line_length=3"],
                "more than once"),
            (["--enable", "line-length-limit:max_line_length=2",
              "--option", "line-length-limit:max_line_length=3"], "more than once"),
            (["--enable", "line-length-limit",
              "--option", "line-length-limit:max_line_length=2",
              "--option", "line-length-limit:max_line_length=2"], "more than once"),
            (["--enable", "line-length-limit", "--option", nesting * ":max_nesting=2"],
                "not in the list of --enable"),
            (["--enable", "line-length-limit:max_length=20,max_line_length=20"],
                "has no option 'max_length'"),
        )
            output = run_main([arguments..., "--", file])
            @test output.error
            @test output.value isa ArgumentError
            @test occursin(message, output.value.msg)
            @test !occursin("Processing file", output.output)
        end
        # A rule that does not exist is an unknown rule, in either flag.
        for arguments in (
            ["--option", "no-such-rule:limit=2"],
            ["--enable", "line-length-limit", "--option", "no-such-rule:limit=2"],
            ["--enable", "no-such-rule", "--option", "no-such-rule:limit=2"],
        )
            output = run_main([arguments..., "--", file])
            @test output.error
            @test output.value isa ArgumentError
            @test occursin("Unknown rules: 'no-such-rule'.", output.value.msg)
            @test !occursin("Processing file", output.output)
        end
        # All the unknown rules of both flags are in the message, once each and in order.
        output = run_main(["--enable", "zz-rule", "a-rule:x=1", "line-length-limit",
                           "--option", "a-rule:y=2", "zz-rule:z=3", "--", file])
        @test output.error
        @test output.value isa ArgumentError
        @test output.value.msg == "Unknown rules: 'a-rule', 'zz-rule'."
    end
end

@testitem "The values of a flag that is given more than once" begin
    flatten = JuliaCheck._flatten

    @test flatten(Vector{Vector{String}}()) == String[]
    @test flatten([["a", "b"], ["c"]]) == ["a", "b", "c"]
    @test flatten([["a"], String[], ["b"]]) == ["a", "b"]
    # Whatever the type of the lists that the parser of the arguments gives.
    @test flatten(Any[]) == String[]
    @test flatten(Any[Any["a"], Any["b", "c"]]) == ["a", "b", "c"]
    flattened = flatten([[SubString("xab", 2)], [SubString("cd")]])
    @test flattened == ["ab", "cd"]
    @test flattened isa Vector{String}
end

@testitem "An option taken from another rule" begin
    using JuliaSyntax: SourceFile
    using JuliaCheck: Analysis, RuleOptions
    using .RuleOptions: lending_rules, merge_settings, share_settings!

    short_hand = Analysis.ShortHandFunctionTooComplicated.Check
    line_length = Analysis.LineLengthLimit.Check
    short_id = "short-hand-function-too-complicated"

    # The lender can be given settings when only the rule that uses them is enabled.
    lenders = lending_rules([short_hand, line_length], [short_id])
    @test lenders == Set(["line-length-limit"])
    enabled = Dict(short_id => Dict{Symbol, String}())
    extra = Dict("line-length-limit" => Dict(:max_line_length => "40"))
    @test haskey(merge_settings(enabled, extra; lenders=lenders), "line-length-limit")
    @test_throws ArgumentError merge_settings(enabled, extra)

    settings = Dict{String, Dict{Symbol, Any}}(
        short_id => Dict{Symbol, Any}(),
        "line-length-limit" => Dict{Symbol, Any}(:max_line_length => 40))
    share_settings!(settings, [short_hand, line_length])
    @test settings[short_id] == Dict{Symbol, Any}(:max_line_length => 40)

    function lines_reported(code::String; options...)::Vector{Int}
        checks = Analysis.AbstractCheck[short_hand(; options...)]
        return [v.linepos[1] for v in Analysis.run_analysis(SourceFile(code), checks)]
    end
    definition = "f(values) = sum(abs(value) for value in values)"  # 47 characters
    @test isempty(lines_reported(definition))
    @test lines_reported(definition; max_line_length=40) == [1]
    # Each line counts on its own, and not the definition as a whole.
    wrapped = "f(values) =\n    sum(abs(value) for value in values)"
    @test isempty(lines_reported(wrapped; max_line_length=45))
    # The indentation counts, a comment after the definition does not.
    @test lines_reported("    " * definition; max_line_length=48) == [1]
    @test isempty(lines_reported("g(x) = x  # " * "a"^100))
    # A character outside ASCII counts as one, also at the end of the definition.
    @test isempty(lines_reported("g() = \"" * "é"^50 * "\""; max_line_length=80))
end

@testitem "The pure functions of functions-in-boolean-expressions" begin
    import IOCapture

    mktempdir() do dir
        file = joinpath(dir, "a.jl")
        write(file, "x = isempty(a) && b && c\ny = a && Base.isodd(n) && c\n")
        config = joinpath(dir, "config.toml")
        write(config, """
            [options.functions-in-boolean-expressions]
            pure_functions = ["isempty", "Base.isodd"]
            """)

        "The number of reports on the file with the extra arguments."
        function reports(arguments...)
            result = IOCapture.capture() do
                JuliaCheck.main(String[file, "--output", "simple", "--enable",
                                       "functions-in-boolean-expressions", arguments...])
            end
            return count("Check: functions-in-boolean-expressions", result.output)
        end

        option(value) = ["--option", "functions-in-boolean-expressions:pure_functions=$value"]
        @test reports("--no-config") == 2
        @test reports("--no-config", option("isempty")...) == 1
        @test reports("--no-config", option("isempty+Base.isodd")...) == 0
        @test reports("--no-config", option("isempty+isodd")...) == 1
        @test reports("--config", config) == 0
        # The list of the command line replaces the one of the file.
        @test reports("--config", config, option("")...) == 2
    end
end
