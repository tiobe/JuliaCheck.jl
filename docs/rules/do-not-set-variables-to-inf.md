# `do-not-set-variables-to-inf`

Do not set variables to Inf, Inf16, Inf32 or Inf64.

Severity: 3

## Goal

`Inf` used as a value that stands for "not set" or "no limit" travels through calculations without an error and gives results that are wrong in ways that are hard to trace. Use `missing` or `nothing` for a missing value, and handle the absence of a limit explicitly.

## What is reported

- An assignment of `Inf`, `Inf16`, `Inf32` or `Inf64` (also with a minus sign) to a variable, a field or an element of an array.

## Examples

**Bad style:**

```julia
best_distance::Float64 = Inf
limits[end] = -Inf64
```

**Good style:**

```julia
best_distance::Union{Missing, Float64} = missing
limits[end] = 0.0
```

## Notes

- See also `use-isinf-to-check-for-infinite`.
