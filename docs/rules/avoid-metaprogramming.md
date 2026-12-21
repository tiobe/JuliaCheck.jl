# `avoid-metaprogramming`

Reading and writing macros is tricky. Avoid writing macros.

Severity: 3

## Goal

Macros generate code. Typically, macros make code harder to read because they hide intent. Moreover, many static code checkers and browsers are not made with macros in mind, which limits their usefulness. Until these are improved, macros should be avoided. Meta-programming using `@eval` and `eval` will cause issues that are very hard to find, including loss of performance: code that is built and evaluated at run time cannot be pre-compiled. There are valid use cases for macros that increase code reusability, but in doubt avoid using macros.

> Rationale: code can become harder to understand, to maintain and to reason about.

## What is reported

- The definition of a macro, `macro name(args) ... end`, with or without methods. The report is on the name of the macro.
- A call of the function `eval`: `eval(ex)`, `Core.eval(mod, ex)` and `Base.eval(mod, ex)`, also when the name is written another way: `Base.:eval(mod, ex)` and `var"eval"(ex)`. The report is on the name of the function. It does not matter where the call is: in a function of any form (`function`, the short form, an anonymous function, a `do` block), or at the level of the module.
- A call of the macro `@eval`, also as `Base.@eval` or `Core.@eval`. The report is on the name of the macro. It does not matter where the call is either, so the loops that define a family of methods at the level of a module are reported.
- Each call is reported, also when the calls are nested, `eval(eval(ex))`, or when one is the body of the definition of a method called `eval`.

Not reported:

- A call of any other macro, such as `@enum`, `@inbounds` or `@test`: the macro is written by someone else, and the rule is about writing macros and evaluating code. `@enum` is the good macro of the examples: it is easy to read and to reason about.
- The definition of a method called `eval`, `eval(ex) = Core.eval(Foo, ex)`: it is not a call. Its body is one, and is reported.
- Code that is only written, and not run where it is written: the body of `quote ... end`, `:(...)` and the arguments of `@eval`. A macro that builds code is reported at its definition, and `@eval` at its call.
- `eval` as a value, `map(eval, exprs)` and `exprs .|> eval`, and as the name of a keyword, `f(; eval = true)`: they are not calls the rule can tell from a variable that has the name.
- The method of an object that is called `eval`, `obj.eval(ex)`: only `Core` and `Base` are known to give the function that evaluates code.
- Other ways to build or to run code: `Meta.parse` by itself, which only reads code, `include_string`, `@generated` functions and `invokelatest`.

The rule goes over one file at a time, and it does not know where a name comes from. A function of your own called `eval` that is not the one of the module is reported, as the call is the same.

## Examples

**Bad style:**

```julia
# Using `eval` and `Meta.parse` is bad because code cannot be pre-compiled.
# Moreover, it makes the code insecure.
function string_2_enum(color::String)::ColorEnum
    color_string_vec::Vector{String} = string.(instances(ColorEnum))
    if !(color in color_string_vec)
        error("Color $color not found")
    end

    return eval(Meta.parse("AlignmentCoreModels.$color"))
end
```

```julia
macro twice(expression)
    return quote
        $(esc(expression))
        $(esc(expression))
    end
end
```

```julia
for name in (:alpha, :beta)
    @eval $name() = 1
end
```

**Good style:**

```julia
# @enum is a "good macro" because it is easy to reason about and to read.
@enum ColorEnum begin
    RED
    GREEN
    FIR
    NIR
end

function string_2_enum(color::String)::ColorEnum
    color_string_vec = string.(instances(ColorEnum))
    index_vec = findfirst(==(color), color_string_vec)

    if isnothing(index_vec)
        error("Color: $color not found")
    end

    return ColorEnum(first(index_vec))
end
```

```julia
# Julian style
@enum ColorEnum begin
    RED
    GREEN
    FIR
    NIR
end

ColorEnum(::Nothing, color::String) = error("Color: $color not found")
ColorEnum(color_index, ::String) = ColorEnum(color_index)

function ColorEnum(color::String)
    enum_symbols = Symbol.(instances(ColorEnum))
    color_index = findfirst(==(Symbol(color)), enum_symbols)
    return ColorEnum(color_index, color)
end
```
