"""
The configuration file of JuliaCheck, a TOML file with the rules that run and their options.

This module finds the file and reads it, and refuses a file that does not have the shape of
a configuration file. It does not know the rules: whether a rule, an option or the type of a
value is right is for the caller to check, see `RuleOptions.file_settings`.
"""
module ConfigFile

using ..CharacterHelpers: without_byte_order_mark
import TOML

export config_path
export ConfigSettings
export read_config

"""
What a configuration file says: the rules of `enable` and `disable`, the options of each
rule as the values that TOML gives, and the path of the file.
"""
struct ConfigSettings
    path::String
    enable::Vector{String}
    disable::Vector{String}
    options::Dict{String, Dict{Symbol, Any}}
end

"""
The path of the configuration file to read, or `nothing` if there is none to read.

`cli_path` is the value of `--config`, which is returned as it is, whether the file exists
or not. Without it, the file is `juliacheck/config.toml` in the configuration folder, if it
exists. That folder is `XDG_CONFIG_HOME` of `env` if it is set and not empty, and `.config`
in `home` otherwise. With `no_config`, which is `--no-config`, there is no file, and giving
a `cli_path` as well is an error.
"""
function config_path(
        cli_path::Union{String, Nothing}; no_config::Bool=false,
        env::AbstractDict=ENV, home::AbstractString=homedir()
    )::Union{String, Nothing}
    if no_config && !isnothing(cli_path)
        throw(ArgumentError("--config and --no-config cannot be given together."))
    elseif no_config
        return nothing
    elseif !isnothing(cli_path)
        return cli_path
    end
    xdg = get(env, "XDG_CONFIG_HOME", "")
    folder = isempty(xdg) ? joinpath(home, ".config") : xdg
    path = joinpath(folder, "juliacheck", "config.toml")
    return isfile(path) ? path : nothing
end

"""
The settings of the configuration file `path`. It is an `ArgumentError` if the file cannot
be read, is not TOML, or has something else than the tables `rules`, with the lists
`enable` and `disable`, and `options`, with a table for each rule.
"""
function read_config(path::AbstractString)::ConfigSettings
    table = _parse(path)
    _check_keys(table, ("rules", "options"), "the file", path)
    rules = _table(table, "rules", "'rules'", path)
    _check_keys(rules, ("enable", "disable"), "[rules]", path)
    options = Dict{String, Dict{Symbol, Any}}()
    sections = _table(table, "options", "'options'", path)
    for rule in sort!(collect(keys(sections)))
        section = _table(sections, rule, "'options.$rule'", path)
        options[rule] = _symbol_keys(section)
    end
    return ConfigSettings(
        String(path), _rule_list(rules, "enable", path),
        _rule_list(rules, "disable", path), options)
end

"`table` with its keys, which are text, as symbols."
function _symbol_keys(table::AbstractDict)::Dict{Symbol, Any}
    return Dict{Symbol, Any}(Symbol(name) => value for (name, value) in table)
end

"The table of the TOML file `path`."
function _parse(path::AbstractString)::Dict{String, Any}
    if !isfile(path)
        throw(_error(path, "it is not a file."))
    end
    text = try
        without_byte_order_mark(read(path, String))
    catch err
        throw(_error(path, "it cannot be read: " * sprint(showerror, err)))
    end
    parsed = TOML.tryparse(text)
    if parsed isa TOML.ParserError
        throw(_error(path, "it is not TOML: " * sprint(showerror, parsed)))
    end
    return parsed
end

"Refuse a key of `table` that is not one of `known`, the first one by name."
function _check_keys(
        table::AbstractDict, known::Tuple, place::String, path::AbstractString
    )::Nothing
    unknown = sort!([key for key in keys(table) if !(key in known)])
    if !isempty(unknown)
        allowed = join(("'$key'" for key in known), " and ")
        key = first(unknown)
        throw(_error(path, "'$key' is not known in $place, which can have $allowed."))
    end
    return nothing
end

"The table at `key` of `table`, which is empty if there is none."
function _table(
        table::AbstractDict, key::String, name::String, path::AbstractString
    )::AbstractDict
    value = get(table, key, Dict{String, Any}())
    if !(value isa AbstractDict)
        throw(_error(path, "$name must be a table."))
    end
    return value
end

"The list of rules at `key` of the table `rules`, which is empty if there is none."
function _rule_list(rules::AbstractDict, key::String, path::AbstractString)::Vector{String}
    value = get(rules, key, String[])
    if !(value isa AbstractVector && all(rule -> rule isa AbstractString, value))
        throw(_error(path, "'$key' in [rules] must be a list of rule ids."))
    end
    return String[rule for rule in value]
end

function _error(path::AbstractString, problem::String)::ArgumentError
    return ArgumentError("Configuration file '$path': $problem")
end

end # module ConfigFile
