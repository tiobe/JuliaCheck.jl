module AvoidMetaprogramming

# The examples of the rule.

# Calling a macro that is easy to read and to reason about is fine.
@enum ColorEnum begin  # Good
    RED
    GREEN
    FIR
    NIR
end

# Evaluating code that is built at run time is not: it cannot be pre-compiled.
function string_2_enum(color::String)::ColorEnum
    color_string_vec::Vector{String} = string.(instances(ColorEnum))
    if !(color in color_string_vec)
        error("Color $color not found")
    end

    return eval(Meta.parse("AlignmentCoreModels.$color"))  # Bad
end

function string_to_enum(color::String)::ColorEnum
    color_string_vec = string.(instances(ColorEnum))
    index_vec = findfirst(==(color), color_string_vec)

    if isnothing(index_vec)
        error("Color: $color not found")
    end

    return ColorEnum(first(index_vec))  # Good
end

ColorEnum(::Nothing, color::String) = error("Color: $color not found")  # Good
ColorEnum(color_index, ::String) = ColorEnum(color_index)  # Good

function ColorEnum(color::String)  # Good
    enum_symbols = Symbol.(instances(ColorEnum))
    color_index = findfirst(==(Symbol(color)), enum_symbols)
    return ColorEnum(color_index, color)
end

# Writing macros.
macro twice(expression)  # Bad
    return quote
        $(esc(expression))
        $(esc(expression))
    end
end

macro log_call(name, arguments...) :($(esc(name))($(map(esc, arguments)...))) end  # Bad

macro without_methods end  # Bad

# Calling a macro of any kind is not reported, and neither is the macro in a string.
@twice println("twice")  # Good
@inbounds sum(RED_VALUES[1:2])  # Good
Base.@inline string_to_enum("RED")  # Good
@test_logs (:info,) @info "message"  # Good
macro_name = "macro twice"  # Good

# `eval` and `@eval`, in a function and at the top level.
function evaluate_in(mod::Module, expression)
    return Core.eval(mod, expression)  # Bad
end

evaluate_in_base(expression) = Base.eval(Base, expression)  # Bad
value = eval(:(1 + 1))  # Bad
other = (() -> eval(:(2 + 2)))()  # Bad

for name in (:alpha, :beta)
    @eval $name() = 1  # Bad
end

function define_gamma()
    @eval gamma() = 3  # Bad
    Base.@eval delta() = 4  # Bad
    Core.@eval epsilon() = 5  # Bad
    return nothing
end

@eval begin  # Bad
    zeta() = 6
    eta() = 7
end

# What is evaluated is reported at each place: the arguments can have a call too.
eval(eval(:(:(1 + 1))))  # Bad

# The definition of a method named `eval` is not a call of it, its body is.
eval(expression) = Core.eval(AvoidMetaprogramming, expression)  # Bad
eval(mod::Module, expression) = Core.eval(mod, expression)  # Bad
function eval(mod::Module, expression, extra)::Any  # Good
    return Base.eval(mod, expression)  # Bad
end
Base.eval(mod::Module, expression::Symbol) = Core.eval(mod, :($expression))  # Bad
function eval end  # Good

# The name of `eval` can be written in other ways, and they are the same calls.
Base.:eval(AvoidMetaprogramming, :(1 + 1))  # Bad
Core.:eval(AvoidMetaprogramming, :(1 + 1))  # Bad
var"eval"(:(1 + 1))  # Bad
Base.var"eval"(AvoidMetaprogramming, :(1 + 1))  # Bad
Base.:eval(mod::Module, expression::Int) = 1  # Good

# Not reported: another function or method, a value, and code that is only written.
obj.eval(1)  # Good
evaluate(1)  # Good
evalpoly(1, (1, 2))  # Good
function keyword_eval(; eval = true)  # Good
    return eval
end
Meta.parse("1 + 1")  # Good
template = quote
    eval(:(1 + 1))  # Good
    @eval gamma() = 3  # Good
end
quoted = :(eval(:(1 + 1)))  # Good
expression = @eval(begin  # Bad
    1 + 1
end)

end # module AvoidMetaprogramming
