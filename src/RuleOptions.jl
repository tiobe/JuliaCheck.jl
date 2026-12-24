module RuleOptions

using ..Analysis: AbstractCheck, id, options, path_options, shared_options

export combine_rules
export create_check
export file_settings
export layer_settings
export lending_rules
export merge_settings
export parse_option_arguments
export parse_rule_arguments
export rule_settings
export select_rules
export share_settings!

"""
Split the arguments of `--enable`, `rule-id` or `rule-id:name=value`, into the settings of
each rule. More than one setting of a rule can be in an argument, separated by commas,
`rule-id:name=value,other=value`, so a value cannot have a comma in it. The settings are not
checked against the options of the rule, see `rule_settings`. A rule that is given more than
once gets all its settings, and a rule that is given without a setting has an empty one,
unless `require_settings` says that it is an error.
"""
function parse_rule_arguments(
        arguments::AbstractVector{<:AbstractString}; require_settings::Bool=false
    )::Dict{String, Dict{Symbol, String}}
    parsed = Dict{String, Dict{Symbol, String}}()
    for argument in arguments
        colon = findfirst(':', argument)
        if isnothing(colon) && !require_settings
            get!(parsed, String(argument), Dict{Symbol, String}())
            continue
        elseif isnothing(colon) || colon == 1
            throw(_malformed(argument, require_settings))
        end
        rule = String(argument[1:prevind(argument, colon)])
        settings = get!(parsed, rule, Dict{Symbol, String}())
        for setting in split(argument[nextind(argument, colon):end], ',')
            equals = findfirst('=', setting)
            if isnothing(equals) || equals == 1
                throw(_malformed(argument, require_settings))
            end
            name = Symbol(setting[1:prevind(setting, equals)])
            text = String(setting[nextind(setting, equals):end])
            _add_setting!(settings, rule, name, text)
        end
    end
    return parsed
end

"""
Split the arguments of `--option`, `rule-id:name=value`, like `parse_rule_arguments`, but
each of them has to give at least one setting: `--option` sets an option, it does not
enable a rule.
"""
function parse_option_arguments(
        arguments::AbstractVector{<:AbstractString}
    )::Dict{String, Dict{Symbol, String}}
    return parse_rule_arguments(arguments; require_settings=true)
end

"""
The settings of `enabled`, from the rules of `--enable`, and of `extra`, from `--option`, as
one for each rule. An option that is given twice is an error, in one of them or in both. If
there are rules in `enabled`, they are the rules that run, and it is an error to set an
option of another rule, unless an enabled rule takes options from it, as `lenders` says; if
there are none, every rule runs, so any rule can have settings.
The rules and the options are looked at in alphabetical order, so that when more than one
is wrong, the error is always about the same one, and not about the first that the hash of
the names gives.
"""
function merge_settings(
        enabled::AbstractDict{String, Dict{Symbol, String}},
        extra::AbstractDict{String, Dict{Symbol, String}};
        lenders::AbstractSet{String}=Set{String}()
    )::Dict{String, Dict{Symbol, String}}
    merged = Dict{String, Dict{Symbol, String}}(rule => copy(s) for (rule, s) in enabled)
    for (rule, settings) in _sorted(extra)
        if !isempty(enabled) && !haskey(enabled, rule) && !(rule in lenders)
            throw(ArgumentError(
                "Rule '$rule' has settings with --option, but it is not in the list of " *
                "--enable."))
        end
        target = get!(merged, rule, Dict{Symbol, String}())
        for (name, text) in _sorted(settings)
            _add_setting!(target, rule, name, text)
        end
    end
    return merged
end

"""
The rules to enable and to disable, from the ones of the command line, `--enable` and
`--disable`, and the ones of the configuration file. `--enable` replaces the list of the
file, and takes its rules out of the rules that the file disables, so that a rule of
`--enable` runs whatever the file says. `--disable` adds to the rules that the file
disables.
"""
function combine_rules(
        cli_enable::AbstractVector{String}, cli_disable::AbstractVector{String},
        file_enable::AbstractVector{String}, file_disable::AbstractVector{String}
    )::Tuple{Vector{String}, Vector{String}}
    enable = isempty(cli_enable) ? file_enable : cli_enable
    disable = union(setdiff(file_disable, cli_enable), cli_disable)
    return (unique(enable), disable)
end

"""
The rules of `all_ids` that run, in the order of `all_ids`: the ones of `enable` that are
not in `disable`, or, if `enable` is empty, all the ones that are not in `disable`.
"""
function select_rules(
        all_ids::AbstractVector{String}, enable::AbstractVector{String},
        disable::AbstractVector{String}
    )::Vector{String}
    enabled = isempty(enable) ? all_ids : filter(in(enable), all_ids)
    return filter(!in(disable), enabled)
end

"""
The options of `below` with the ones of `above` over them: the settings of the
configuration file under the ones of the command line. An option that is in both has the
value of `above`.
"""
function layer_settings(
        below::AbstractDict{Symbol, Any}, above::AbstractDict{Symbol, Any}
    )::Dict{Symbol, Any}
    return merge(Dict{Symbol, Any}(below), above)
end

"""
The rules that the rules in `rules` take options from, see `shared_options`. `checks` are
the types of all the checks.
"""
function lending_rules(checks::AbstractVector, rules)::Set{String}
    return Set{String}(
        lender for check in checks if id(check()) in rules
        for lender in values(shared_options(check))
    )
end

"""
Give each check the settings that it takes from another rule, see `shared_options`.
`settings` has the settings of every rule, and `checks` are the types of all the checks.
"""
function share_settings!(
        settings::AbstractDict{String, Dict{Symbol, Any}}, checks::AbstractVector
    )::Nothing
    for check in checks
        for (name, lender) in pairs(shared_options(check))
            if haskey(settings[lender], name)
                settings[id(check())][name] = settings[lender][name]
            end
        end
    end
    return nothing
end

"The pairs of a dictionary ordered by key, so that what is done with them has an order."
_sorted(dictionary::AbstractDict)::Vector{<:Pair} = sort!(collect(dictionary); by=first)

function _add_setting!(
        settings::Dict{Symbol, String}, rule::AbstractString, name::Symbol, text::String
    )::Nothing
    if haskey(settings, name)
        throw(ArgumentError("Option '$name' of rule '$rule' is given more than once."))
    end
    settings[name] = text
    return nothing
end

function _malformed(argument::AbstractString, require_settings::Bool)::ArgumentError
    use = require_settings ? "rule-id:option=value[,option=value...]" :
        "rule-id or rule-id:option=value[,option=value...]"
    kind = require_settings ? "a setting of a rule" : "a rule or a setting of a rule"
    return ArgumentError("'$argument' is not $kind: use $use.")
end

"""
The settings of the rule `rule`, which has the type of check `check_type`: the values of
`settings`, which are text, converted to the type of each option of the rule. It is an
error to give an option that the rule does not have, or a value that is not of its type, and
when more than one is wrong the error is about the first in alphabetical order.
"""
function rule_settings(
        check_type::Type{<:AbstractCheck}, settings::AbstractDict{Symbol, String}
    )::Dict{Symbol, Any}
    known = options(check_type)
    rule = id(check_type())
    converted = Dict{Symbol, Any}()
    for (name, text) in _sorted(settings)
        if !haskey(known, name)
            throw(ArgumentError(_unknown_option(known, rule, name)))
        end
        converted[name] = _convert(known[name], text, rule, name)
    end
    return converted
end

"""
The settings of the rule of `check_type` from the configuration file `path`, where `values`
are the values that TOML gives. Unlike on the command line a value is not converted from
text: it has to have the type of its option. A relative path, in an option of
`path_options`, is relative to the folder of the file. An error names the file.
"""
function file_settings(
        check_type::Type{<:AbstractCheck},
        values::AbstractDict{Symbol, Any},
        path::AbstractString
    )::Dict{Symbol, Any}
    known = options(check_type)
    rule = id(check_type())
    where_ = "Configuration file '$path':"
    converted = Dict{Symbol, Any}()
    for (name, value) in _sorted(values)
        if !haskey(known, name)
            throw(ArgumentError("$where_ " * _unknown_option(known, rule, name)))
        end
        type = known[name]
        typed = _typed(type, value)
        if isnothing(typed)
            shown = repr(value)
            throw(ArgumentError(
                "$where_ option '$name' of rule '$rule' needs a value of type $type, " *
                "not $shown."))
        end

        if name in path_options(check_type) && !isempty(typed)
            typed = joinpath(dirname(abspath(path)), typed)
        end
        converted[name] = typed
    end
    return converted
end

function _unknown_option(known::NamedTuple, rule::AbstractString, name::Symbol)::String
    available = isempty(known) ? "The rule has no options" :
        "Its options are " * join(keys(known), ", ")
    return "Rule '$rule' has no option '$name'. $available."
end

"`value` as a value of the type of an option, or `nothing` if it is not of that type."
_typed(::Type, value) = nothing
_typed(::Type{String}, value::AbstractString) = String(value)

function _typed(::Type{Vector{String}}, value::AbstractVector)
    is_text = all(item -> item isa AbstractString, value)
    return is_text ? String.(value) : nothing
end

# `true` is an `Integer` in Julia, and not a number in TOML.
function _typed(type::Type{<:Integer}, value::Integer)
    fits = !(value isa Bool) && typemin(type) <= value <= typemax(type)
    return fits ? type(value) : nothing
end

function _typed(type::Type{<:AbstractFloat}, value::Real)
    fits = !(value isa Bool) && isfinite(value)
    return fits ? type(value) : nothing
end

# `Bool <: Integer`, so a `Bool` option needs its own method, or it would take any integer.
_typed(::Type{Bool}, value::Integer) = value isa Bool ? value : nothing

"The check of type `check_type` with the given settings, see `rule_settings`."
function create_check(
    check_type::Type{<:AbstractCheck}, settings::AbstractDict{Symbol, Any}
)::AbstractCheck
    return check_type(; settings...)
end

function _convert(::Type{String}, text::AbstractString, rule, name)::String
    return String(text)
end

"What separates the items of a list in a setting: a comma separates the settings."
const LIST_SEPARATOR = '+'

# The items are written as they are, and no space around one is taken off, as for a number.
# An empty text is the empty list, which replaces a list of the configuration file.
function _convert(::Type{Vector{String}}, text, rule, name)::Vector{String}
    isempty(text) && return String[]
    items = String.(split(text, LIST_SEPARATOR))
    if any(item -> isempty(item) || item != strip(item), items)
        throw(ArgumentError(
            "Option '$name' of rule '$rule' needs a list of values separated by " *
            "'$LIST_SEPARATOR', not '$text'. Write it with no empty value and no spaces."))
    end
    return items
end

"The text of a whole number: an optional sign and decimal digits, and nothing else."
const WHOLE_NUMBER = r"\A[+-]?[0-9]+\z"

"The text of a decimal number: a whole number, or with a fraction and an exponent."
const DECIMAL_NUMBER = r"\A[+-]?([0-9]+(\.[0-9]*)?|\.[0-9]+)([eE][+-]?[0-9]+)?\z"

# A number is written in decimal digits and nothing else, so that what a setting accepts is
# one thing that is simple to document, and not what `tryparse` accepts: it also takes
# whitespace around the number, `0x10`, `Inf` and `NaN`, which would become part of what
# the command line accepts for ever.
function _convert(type::Type{<:Integer}, text, rule, name)
    return _number(type, WHOLE_NUMBER, text, rule, name)
end

function _convert(type::Type{<:AbstractFloat}, text, rule, name)
    return _number(type, DECIMAL_NUMBER, text, rule, name)
end

function _number(type::Type{<:Number}, pattern::Regex, text, rule, name)
    value = occursin(pattern, text) ? tryparse(type, text) : nothing
    if isnothing(value)
        throw(ArgumentError(
            "Option '$name' of rule '$rule' needs a value of type $type, not '$text'. " *
            "Write it with decimal digits and no spaces."))
    end
    return value
end

function _convert(::Type{Bool}, text, rule, name)::Bool
    if !(text in ("true", "false"))
        throw(ArgumentError(
            "Option '$name' of rule '$rule' needs true or false, not '$text'."))
    end
    return text == "true"
end

function _convert(type::Type, text, rule, name)
    throw(ArgumentError(
        "Option '$name' of rule '$rule' has the type $type, which a setting cannot give."))
end

end # module RuleOptions
