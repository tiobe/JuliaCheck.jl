# `do-not-set-variables-to-inf`

Do not set variables to Inf, Inf16, Inf32 or Inf64.

Severity: 3

## Goal

`Inf` used as a value that stands for "not set" or "no limit" travels through calculations without an error and gives results that are wrong in ways that are hard to trace. Use `missing` or `nothing` for a missing value, and handle the absence of a limit explicitly.

## What is reported

- An assignment of `Inf`, `Inf16`, `Inf32` or `Inf64` (also with a minus sign) to a variable, a field or an element of an array.
- A keyword argument of a call, like `request(url; timeout = Inf)`, and a default value of a parameter in a signature, like `function wait_for(; maxtime = Inf)`, are not reported: they give a value to a parameter of a function, and not to a variable. A parenthesized assignment that is an argument, like `f((limit = Inf))`, looks the same in the syntax tree as a keyword argument, and is not reported either.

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
