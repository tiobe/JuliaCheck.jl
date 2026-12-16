# `document-constants`

Constants must have a docstring.

Severity: 7

## Goal

The name of a constant says little about its meaning, its unit or where its value comes from. A docstring is the place for that, and it shows up in the documentation of the module.

## What is reported

- A `const` declaration without a docstring directly above it. The message names the constant.
- A constant with a parameterized type as its value, like `const Numbers = Union{Int, Float64}` or `const Names = Vector{String}`, is a type alias and does not need a docstring.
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
