# `do-not-set-variables-to-nan`

Do not set variables to NaN, NaN16, NaN32 or NaN64.

Severity: 3

## Goal

`NaN` used as a value that stands for "not set" spreads through calculations, and it is not equal to itself, so it is easy to miss. Use `missing` or `nothing` for a missing value.

## What is reported

- An assignment of `NaN`, `NaN16`, `NaN32` or `NaN64` to a variable, a field or an element of an array.
- A keyword argument of a call, like `plot(data; missing_value = NaN)`, a default value of a parameter in a signature, like `function fill_with(; value = NaN)`, and a field of a named tuple, like `(value = NaN, count = 3)`, are not reported: they give a value to a parameter of a function or to a field of a tuple, and not to a variable. An assignment inside them, like `plot(data; missing_value = (value = NaN))`, or in an operation, like `(value = NaN) + 2`, is reported. A parenthesized assignment that is an argument, like `f((value = NaN))`, looks the same in the syntax tree as a keyword argument, and is not reported either.
- A calculation that results in `NaN`, like `Inf - Inf`, is not found.

## Examples

**Bad style:**

```julia
measurement::Float64 = NaN
readings[end] = NaN32
```

**Good style:**

```julia
measurement::Union{Missing, Float64} = missing
readings[end] = 0.0
```

## Notes

- See also `use-isnan-to-check-for-nan`.
