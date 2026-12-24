module JuliaCheck

using ArgParse: ArgParseSettings, project_version, @add_arg_table!, parse_args
using InteractiveUtils
using JuliaSyntax: first_byte, last_byte, ParseError, SourceFile

include("AnnotationHelpers.jl")
include("Properties.jl")
include("TypeHelpers.jl")
include("SyntaxNodeHelpers.jl")
include("GlobalVariableHelpers.jl")
include("TypeAliasHelpers.jl")
include("FunctionNameHelpers.jl")
include("ContainerHelpers.jl")
include("SymbolTable.jl")
include("Analysis.jl")
using .Analysis
include("CharacterHelpers.jl")
include("ConfigFile.jl")
using .ConfigFile: ConfigSettings, config_path, read_config
include("DiffHelpers.jl")
using .DiffHelpers: ChangedLines, changed_lines, is_on_changed_lines, repository_path
include("Output.jl")
using .Output
include("RuleOptions.jl")
using .RuleOptions: combine_rules, create_check, file_settings, layer_settings,
    lending_rules, merge_settings, parse_option_arguments, parse_rule_arguments,
    rule_settings, select_rules, share_settings!
include("MutatingFunctionsHelpers.jl")
include("WhitespaceHelpers.jl")
include("BracketHelpers.jl")
include("CommentHelpers.jl")
include("FloatingPointHelpers.jl")
include("LineHelpers.jl")
include("IndentationHelpers.jl")
include("OrderingHelpers.jl")
include("CopyrightHelpers.jl")
include("IterationHelpers.jl")
include("RedefinitionHelpers.jl")
include("MetaprogrammingHelpers.jl")
include("BroadcastHelpers.jl")
include("SpecialValueHelpers.jl")

export main

Analysis.discover_checks()
Output.discover_violation_printers()

function _parse_commandline(args::Vector{String})
    s = ArgParseSettings(
            description="Code checker for Julia programming language.",
            epilog="""
            Write the input files first, and the flags after them. '--enable', '--disable'
            and '--option' take a list of values, so input files that come after them are
            read as part of that list, unless they are separated from it with '--'.
            An option of a rule is set with 'rule-id:option=value', as in
            'line-length-limit:max_line_length=100', with '--enable' or with '--option',
            which does not select the rule. Several options of a rule are separated by
            commas, the values of an option that is a list by '+', and a flag can be given
            more than once.
            The rules and their options can also be set in a configuration file, by default
            '~/.config/juliacheck/config.toml'. The command line wins over the file.
            """,
            add_version=true,
            version=project_version(joinpath(@__DIR__, "..", "Project.toml")))

    shorthand_ids = map(shorthand, get_available_printers())
    printer_string = join(shorthand_ids, ", ")
    @add_arg_table! s begin
        "--enable"
            help = "List of rules to check on the given files. A rule can be followed " *
                "by settings, as in rule-id:option=value,option=value."
            arg_type = String
            nargs = '+'
            action = :append_arg
            dest_name = "rules"
        "--disable"
            help = "List of rules not to check, also not when the configuration file " *
                "enables them."
            arg_type = String
            nargs = '+'
            action = :append_arg
            dest_name = "disabled"
        "--option"
            help = "Settings of rules, as in rule-id:option=value,option=value. It does " *
                "not select the rules that are checked, see --enable."
            arg_type = String
            nargs = '+'
            action = :append_arg
            dest_name = "options"
        "--config"
            help = "Read the rules and their options from this TOML file, and not from " *
                "the one in the home folder."
            arg_type = String
        "--no-config"
            help = "Do not read any configuration file."
            action = :store_true
        "--verbose", "-v"
            help = "Print debugging information."
            action = :store_true
        "--ast"
            help = "Print syntax tree for each input file."
            action = :store_true
        "--llt"
            help = "Print lossless tree for each input file."
            action = :store_true
        "--output"
            help = "Select output type. Allowed types: $(printer_string)."
            arg_type = String
            default = "highlighting"
        "--outputfile"
            help = "Write output to the given file. If left empty, this will write to " *
                "command line."
            arg_type = String
        "--diff"
            help = "Report only the findings on the lines that this diff adds or " *
                "changes, as written by 'git diff --unified=0'."
            arg_type = String
        "infiles"
            help = "One or more Julia files or directories to check with available rules."
            nargs = '+'
            arg_type = String
            required = true
    end

    return parse_args(args, s)
end

"""
The values of a flag that can be given more than once, as one list. The values of each
time that the flag is given are a list, whatever the type of the lists that the parser of
the arguments gives.
"""
function _flatten(lists::AbstractVector)::Vector{String}
    return String[String(value) for list in lists for value in list]
end

"The settings of a rule that is enabled without any setting."
const NO_SETTINGS = Dict{Symbol, String}()

"The settings of each rule, with the values of the types of its options."
const RuleSettings = Dict{String, Dict{Symbol, Any}}

"""
The checks to run and the settings of each of them, from the parsed `arguments` of the
command line and the configuration file. Everything that is wrong in either is an error,
also the settings of a rule that does not run.
"""
function _configure(arguments::AbstractDict)::Tuple{Vector, RuleSettings}
    config = _read_configuration(arguments)

    enabled_arguments = parse_rule_arguments(_flatten(arguments["rules"]))
    option_arguments = parse_option_arguments(_flatten(arguments["options"]))
    cli_enable = collect(keys(enabled_arguments))
    cli_disable = _flatten(arguments["disabled"])
    available_checks = map(c -> c(), subtypes(Analysis.AbstractCheck))
    all_ids = String[id(c) for c in available_checks]
    _refuse_unknown_rules(
        all_ids, union(cli_enable, cli_disable, keys(option_arguments)), config)

    check_types = map(typeof, available_checks)
    lenders = lending_rules(check_types, cli_enable)
    cli_settings = merge_settings(enabled_arguments, option_arguments; lenders=lenders)
    settings = RuleSettings()
    for check in available_checks
        rule = id(check)
        from_file = file_settings(
            typeof(check), get(config.options, rule, Dict{Symbol, Any}()), config.path)
        from_cli = rule_settings(typeof(check), get(cli_settings, rule, NO_SETTINGS))
        settings[rule] = layer_settings(from_file, from_cli)
    end
    share_settings!(settings, check_types)

    enable, disable = combine_rules(cli_enable, cli_disable, config.enable, config.disable)
    for rule in sort!(intersect(enable, disable))
        @info "Rule '$rule' is both enabled and disabled, so it does not run."
    end
    selected = Set(select_rules(all_ids, enable, disable))
    return (filter(c -> id(c) in selected, available_checks), settings)
end

"The configuration file that applies to `arguments`, an empty one if there is none."
function _read_configuration(arguments::AbstractDict)::ConfigSettings
    path = config_path(arguments["config"]; no_config=arguments["no-config"])
    if isnothing(path)
        return ConfigSettings("", String[], String[], RuleSettings())
    end

    @debug "Using the configuration file '$path'."
    return read_config(path)
end

"""
Refuse the rules of the command line, `cli_rules`, and of the configuration file that are
not in `all_ids`, all of them in one error.
"""
function _refuse_unknown_rules(
        all_ids::Vector{String}, cli_rules::AbstractVector, config::ConfigSettings
    )::Nothing
    file_rules = union(config.enable, config.disable, keys(config.options))
    unknown = sort!(setdiff(union(cli_rules, file_rules), all_ids))
    if isempty(unknown)
        return nothing
    end
    quoted(rules) = join(("'$rule'" for rule in rules), ", ")
    message = "Unknown rules: $(quoted(unknown))."
    in_file = filter(in(file_rules), unknown)
    if !isempty(in_file)
        message *= " The configuration file '$(config.path)' has $(quoted(in_file))."
    end
    throw(ArgumentError(message))
end

"""
Check the files that `args` name. A file that cannot be parsed is reported and left out, the
other files are still checked, and the result is then 1, which is the exit status of
`julia -m JuliaCheck`. Otherwise the result is `nothing`.
"""
function @main(args::Vector{String})::Union{Int, Nothing}
    if isempty(args)
        _parse_commandline(["-h"])
        return nothing
    end
    arguments = _parse_commandline(args)

    # arguments can be empty in the case you only pass -version:
    # terminate early if that is the case
    if isnothing(arguments)
        return nothing
    end

    if arguments["verbose"]
        ENV["JULIA_DEBUG"] = "Main,JuliaCheck"
    end

    violation_printer = select_violation_printer(arguments["output"])
    output_file_arg = parse_output_file_arg(violation_printer, arguments["outputfile"])

    changes = _read_changes(arguments["diff"])
    checks_to_run, settings = _configure(arguments)
    # A check refuses a setting that is not good for it, which is to be known before the
    # first file is read, and not after the first file has been processed.
    foreach(c -> create_check(typeof(c), settings[id(c)]), checks_to_run)
    violations::Vector{Violation} = []
    has_unparsed_file = false
    for in_file::String in _get_files_to_analyze(arguments["infiles"])
        if !(isfile(in_file))
            @error ">> Error: cannot read '$in_file' as a file."
        else
            print("\n>> Processing file '")
            printstyled(in_file; color=:green)
            print("'...\n")

            sourcefile::SourceFile = SourceFile(; filename=in_file)

            # Reinstantiate Checks to clear any variables they might have
            fresh_checks::Vector{AbstractCheck} =
                map(c -> create_check(typeof(c), settings[id(c)]), checks_to_run)

            try
                new_violations = Analysis.run_analysis(sourcefile, fresh_checks;
                    print_ast=arguments["ast"],
                    print_llt=arguments["llt"])
                append!(violations, new_violations)
            catch exception
                exception isa ParseError || rethrow()
                has_unparsed_file = true
                @error ">> Error: cannot parse '$in_file', it is not checked.\n" *
                    sprint(showerror, exception)
            end
        end
    end
    reported = _on_changed_lines(violations, changes)
    left_out = isnothing(changes) ? nothing : length(violations) - length(reported)
    print_violations(violation_printer, output_file_arg, reported, left_out)
    println()
    return has_unparsed_file ? 1 : nothing
end

"The changed lines of the diff in `diff_file`, or `nothing` without a diff."
function _read_changes(diff_file::Union{String, Nothing})::Union{ChangedLines, Nothing}
    return isnothing(diff_file) ? nothing : changed_lines(read(diff_file, String))
end

"""
The violations that start on a changed line, all of them if `changes` is `nothing`. The
paths of a diff are relative to the repository, which is `GITHUB_WORKSPACE` or the current
folder.
"""
function _on_changed_lines(
        violations::Vector{Violation}, changes::Union{ChangedLines, Nothing}
    )::Vector{Violation}
    isnothing(changes) && return violations
    root = get(ENV, "GITHUB_WORKSPACE", pwd())
    return filter(violations) do violation
        path = repository_path(violation.sourcefile.filename, root)
        return is_on_changed_lines(path, violation.linepos[1], changes)
    end
end

function _has_julia_ext(file_arg::String)::Bool
    return lowercase(splitext(file_arg)[end]) == ".jl"
end

function _find_julia_files(directory::String)::Vector{String}
    per_folder = map(collect(walkdir(directory))) do (root, _, files)
        return abspath.(joinpath.(root, filter(_has_julia_ext, files)))
    end
    return reduce(vcat, per_folder; init=String[])
end

"The Julia files that `element` of the command line names: a file or a folder."
function _files_of(element::String)::Vector{String}
    if isfile(element) && _has_julia_ext(element)
        return [element]
    elseif isdir(element)
        return _find_julia_files(element)
    end

    return error("No Julia file found at $element")
end

function _get_files_to_analyze(file_arg::Vector{String})::Vector{String}
    return reduce(vcat, map(_files_of, file_arg); init=String[])
end

if endswith(PROGRAM_FILE, "run_debugger.jl") || abspath(PROGRAM_FILE) == @__FILE__
    exit(something(main(ARGS), 0))
end

end # module JuliaCheck
