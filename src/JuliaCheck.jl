module JuliaCheck

using JuliaSyntax: first_byte, last_byte, ParseError, SourceFile
using ArgParse: ArgParseSettings, project_version, @add_arg_table!, parse_args
using InteractiveUtils

include("Properties.jl")
include("TypeHelpers.jl")
include("SyntaxNodeHelpers.jl")
include("GlobalVariableHelpers.jl")
include("TypeAliasHelpers.jl")
include("ContainerHelpers.jl")
include("SymbolTable.jl")
include("Analysis.jl")
include("RuleOptions.jl")
include("Output.jl")
include("MutatingFunctionsHelpers.jl")
include("WhitespaceHelpers.jl")
include("CommentHelpers.jl")
include("FloatingPointHelpers.jl")
include("LineHelpers.jl")
include("IndentationHelpers.jl")
include("OrderingHelpers.jl")
include("CharacterHelpers.jl")
include("CopyrightHelpers.jl")
include("IterationHelpers.jl")
include("RedefinitionHelpers.jl")
include("MetaprogrammingHelpers.jl")
include("BroadcastHelpers.jl")

using .Analysis
using .Output
using .RuleOptions: parse_rule_arguments, parse_option_arguments, merge_settings,
    rule_settings, create_check

export main

Analysis.discover_checks()
Output.discover_violation_printers()

function _parse_commandline(args::Vector{String})
    s = ArgParseSettings(
            description="Code checker for Julia programming language.",
            epilog="""
            Write the input files first, and the flags after them. '--enable' and '--option'
            take a list of values, so input files that come after them are read as part of
            that list, unless they are separated from it with '--'.
            An option of a rule is set with 'rule-id:option=value', as in
            'line-length-limit:max_line_length=100', with '--enable' or with '--option',
            which does not select the rule. Several options of a rule are separated by
            commas, and a flag can be given more than once.
            """,
            add_version=true, version=project_version(joinpath(@__DIR__, "..", "Project.toml")))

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
        "--option"
            help = "Settings of rules, as in rule-id:option=value,option=value. It does " *
                "not select the rules that are checked, see --enable."
            arg_type = String
            nargs = '+'
            action = :append_arg
            dest_name = "options"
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
            help = "Write output to the given file. If left empty, this will write to command line."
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

    enabled_arguments = parse_rule_arguments(_flatten(arguments["rules"]))
    option_arguments = parse_option_arguments(_flatten(arguments["options"]))
    rules_arg = Set(keys(enabled_arguments))
    available_checks = map(c -> c(), subtypes(Analysis.Check))
    unknown = setdiff(union(rules_arg, keys(option_arguments)), map(id, available_checks))
    if !isempty(unknown)
        names = join(("'$name'" for name in sort!(collect(unknown))), ", ")
        throw(ArgumentError("Unknown rules: $names."))
    end
    rule_arguments = merge_settings(enabled_arguments, option_arguments)
    checks_to_run = filter(c -> isempty(rules_arg) || id(c) in rules_arg, available_checks)
    settings = Dict(
        id(c) => rule_settings(typeof(c), get(rule_arguments, id(c), NO_SETTINGS))
        for c in checks_to_run
    )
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
            fresh_checks::Vector{Check} =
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
    print_violations(violation_printer, output_file_arg, violations)
    println()
    return has_unparsed_file ? 1 : nothing
end

function _has_julia_ext(file_arg::String)::Bool
    return lowercase(splitext(file_arg)[end]) == ".jl"
end

function _get_files_to_analyze(file_arg::Vector{String})::Vector{String}
    file_set = Vector{String}()
    for element in file_arg
        if isfile(element) && _has_julia_ext(element)
            push!(file_set, element)
        elseif isdir(element)
            for (root, _, files) in walkdir(element)
                for file in files
                    if _has_julia_ext(file)
                        push!(file_set, abspath(joinpath(root, file)))
                    end
                end
            end
        else
            error("No Julia file found at $element")
        end
    end
    return file_set
end

if endswith(PROGRAM_FILE, "run_debugger.jl") || abspath(PROGRAM_FILE) == @__FILE__
    exit(something(main(ARGS), 0))
end

end # module JuliaCheck
