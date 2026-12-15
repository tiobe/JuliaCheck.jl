# `do-not-set-variables-to-nan`

Do not set variables to NaN, NaN16, NaN32 or NaN64.

Severity: 3

## Goal

`NaN` used as a value that stands for "not set" spreads through calculations, and it is not equal to itself, so it is easy to miss. Use `missing` or `nothing` for a missing value.

## What is reported

- An assignment of `NaN`, `NaN16`, `NaN32` or `NaN64` to a variable, a field or an element of an array.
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
