# `document-constants`

Constants must have a docstring.

Severity: 7

## Goal

The name of a constant says little about its meaning, its unit or where its value comes from. A docstring is the place for that, and it shows up in the documentation of the module.

## What is reported

- A `const` declaration without a docstring directly above it, or given with `@doc`, as in `@doc "..." const MAX_ITEMS = 10`. A macro call can be between the docstring and the `const`, and the docstring can also name the constant in a statement of its own in the same module, as in `"..." MAX_ITEMS` or `@doc "..." MAX_ITEMS`. The message names the constant.
- A type alias, a constant with a type as its value, does not need a docstring. That is a parameterized type, like `const Numbers = Union{Int, Float64}`, `const Names = Vector{String}` or `const Optional = Union{T, Nothing} where T`, and the name of a type that is known, like `const Index = Int` or the name of a `struct` that the file declares. `global-variables-upper-snake-case` does not report them either.
- A `const` field of a struct, like `const bits::Vector{UInt64}` in a `mutable struct`, is not a constant of the program and is not reported. That holds for a field with a default value, as in a `@kwdef` struct, and for one with a macro call around it.

## Examples

**Bad style:**

```julia
const MAX_ITEMS = 10
const THRESHOLD::Float64 = 3.0
```

**Good style:**

```julia
"The most items a basket can hold."
const MAX_ITEMS = 10

"The threshold in ppm. A value of zero switches the check off."
const THRESHOLD::Float64 = 3.0

const Numbers = Union{Int, Float64}
```
