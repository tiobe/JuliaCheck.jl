module RuleOptions

using ..Analysis: Check, id, options

export parse_rule_arguments, parse_option_arguments, merge_settings, rule_settings,
    create_check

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
option of another rule; if there are none, every rule runs, so any rule can have settings.
The rules and the options are looked at in alphabetical order, so that when more than one
is wrong, the error is always about the same one, and not about the first that the hash of
the names gives.
"""
function merge_settings(
        enabled::AbstractDict{String, Dict{Symbol, String}},
        extra::AbstractDict{String, Dict{Symbol, String}}
    )::Dict{String, Dict{Symbol, String}}
    merged = Dict{String, Dict{Symbol, String}}(rule => copy(s) for (rule, s) in enabled)
    for (rule, settings) in _sorted(extra)
        if !isempty(enabled) && !haskey(enabled, rule)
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
        check_type::Type{<:Check}, settings::AbstractDict{Symbol, String}
    )::Dict{Symbol, Any}
    known = options(check_type)
    rule = id(check_type())
    converted = Dict{Symbol, Any}()
    for (name, text) in _sorted(settings)
        if !haskey(known, name)
            available = isempty(known) ? "The rule has no options" :
                "Its options are " * join(keys(known), ", ")
            throw(ArgumentError("Rule '$rule' has no option '$name'. $available."))
        end
        converted[name] = _convert(known[name], text, rule, name)
    end
    return converted
end

"The check of type `check_type` with the given settings, see `rule_settings`."
function create_check(check_type::Type{<:Check}, settings::AbstractDict{Symbol, Any})::Check
    return check_type(; settings...)
end

function _convert(::Type{String}, text::AbstractString, rule, name)::String
    return String(text)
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
    if text ∉ ("true", "false")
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
