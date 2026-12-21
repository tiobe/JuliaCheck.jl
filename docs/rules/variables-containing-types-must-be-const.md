# `variables-containing-types-must-be-const`

Implement variables that contain types as consts.

Severity: 3

## Goal

A variable can hold a type: a union, `Union{Float64, Nothing}`, a parameterized type, `ParameterizedType{Float32, SubString, Vector{Int32}}`, or the name of a type. It is handy as a short name for a type that is long, and the instances of the type can be made with it. If the variable is a `const`, it is a type alias and it costs nothing. If it is not, it can be given another value at any time, so the compiler cannot know which type it stands for, and the code that uses it is slower. A variable that holds a type must be a `const`.

> Rationale: performance and readability.

## What is reported

- A variable of a module, or of a file, that is assigned a type without `const`. It is reported once for each assignment, on its name, and the message says to write `const`.
- A value is a type when it is a `Union{...}`, another parameterized type like `Vector{Int64}` or `Dict{String, Int}`, such a type with `where` clauses, the name of a type of Julia like `Int` or `String`, also with `Base.` before it, or the name of a struct, an abstract type, a primitive type or a type alias that the same file declares.
- The variable can have a type annotation, `Alias::DataType = Int`, or the keyword `global`, `global Alias = Int`. An assignment in an `if`, an `else` or a `begin` of the module is a variable of the module as well.
- A union that does not have a name is not reported: `value::Union{Nothing, Int}` in a field, in an argument, or as the type that a function returns, is a type in a declaration, and not a variable that holds one.

Not reported:

- A `const`, also written `global const` and `const global`.
- A name with parameters, `Optional{T} = Union{T, Nothing}`: Julia makes it a constant without the keyword.
- A variable in a function, in a `let`, a loop, a `try`, an anonymous function, a comprehension or a macro call: it is not a variable of the module, or it is not known to be one, and a `const` is a syntax error on a variable of a function. `global Alias = Int` in a function is the business of `do-not-create-global-variables-in-functions`.
- A value that is not known to be a type: a call like `typeof(x)` or `eltype(x)`, a name that is not the name of a type that is known, a number. The same goes for modules and functions, `Folder = Base` and `Operation = sin`: the name does not say what they are.
- A tuple of names, `A, B = Int, Float64`, and a chained assignment, `A = B = Int`: it is not known which value goes with which name.

The rule does not know that a variable is changed later. A type that is built in steps and then made a constant, as Julia does in `base/checked.jl`, is reported at each of the steps, and the way to avoid it is to build it in a function or in one expression and to assign it to a `const`.

## Examples

**Bad style:**

```julia
struct ParameterizedType{T <: Number, U <: AbstractString, V <: AbstractVector}
    t::T
    u::U
    v::V
end

MyUnion = Union{Float64, Nothing}

BadAlias = ParameterizedType{Float32, SubString, Vector{Int32}}
```

**Good style:**

```julia
struct ParameterizedType{T <: Number, U <: AbstractString, V <: AbstractVector}
    t::T
    u::U
    v::V
end

const MyUnion = Union{Float64, Nothing}

const TypeAlias = ParameterizedType{Float32, SubString, Vector{Int32}}

my_var = TypeAlias(1.234, "Text", [1, 2, 3])
```

## Notes

- A union that a variable holds is a type, so it is reported here, and also by `implement-unions-as-consts`, which reports only the unions. It used to report every `Union{...}` that was not the value of a `const`, also the union in the type of a field or of an argument, which does not have a name and is fine. It reports a union only when a variable holds it now, and the fix is the same: write `const`.
- The name of an alias is not checked here. `unions-upper-camel-case` checks the name of a union, and `global-variables-upper-snake-case` and `document-constants` do not ask for an upper snake case name or for a docstring for a type alias.
- A variable that is not a `const` is also reported by `avoid-global-variables` and `prefer-const-variables-over-non-const-global-variables`, which are about every global variable, and not about types.
