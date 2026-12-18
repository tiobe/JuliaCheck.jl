module RuleOptions

using ..Analysis: Check, id, options

export parse_rule_arguments, rule_settings, create_check

"""
Split the arguments of `--enable`, `rule-id` or `rule-id:name=value`, into the settings of
each rule. The settings are not checked against the options of the rule, see
`rule_settings`. A rule that is given more than once gets all its settings, and a rule that
is given without a setting has an empty one.
"""
function parse_rule_arguments(
        arguments::AbstractVector{<:AbstractString}
    )::Dict{String, Dict{Symbol, String}}
    parsed = Dict{String, Dict{Symbol, String}}()
    for argument in arguments
        colon = findfirst(':', argument)
        if isnothing(colon)
            get!(parsed, String(argument), Dict{Symbol, String}())
            continue
        end
        rule = argument[1:prevind(argument, colon)]
        setting = argument[nextind(argument, colon):end]
        equals = findfirst('=', setting)
        if isempty(rule) || isnothing(equals) || equals == 1
            throw(ArgumentError(
                "'$argument' is not a rule or a setting of a rule: use rule-id or " *
                "rule-id:option=value."))
        end
        name = Symbol(setting[1:prevind(setting, equals)])
        settings = get!(parsed, String(rule), Dict{Symbol, String}())
        if haskey(settings, name)
            throw(ArgumentError("Option '$name' of rule '$rule' is given more than once."))
        end
        settings[name] = setting[nextind(setting, equals):end]
    end
    return parsed
end

"""
The settings of the rule `rule`, which has the type of check `check_type`: the values of
`settings`, which are text, converted to the type of each option of the rule. It is an
error to give an option that the rule does not have, or a value that is not of its type.
"""
function rule_settings(
        check_type::Type{<:Check}, settings::AbstractDict{Symbol, String}
    )::Dict{Symbol, Any}
    known = options(check_type)
    rule = id(check_type())
    converted = Dict{Symbol, Any}()
    for (name, text) in settings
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
