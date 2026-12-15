# `use-isinf-to-check-for-infinite`

Use isinf to check for infinite values.

Severity: 3

## Goal

Comparing with `Inf` and `-Inf` needs two comparisons to check for both, and misses the other infinite values, like `Inf32`. `isinf` is correct for all of them, and says what is meant.

## What is reported

- A comparison with `Inf`, `Inf16`, `Inf32` or `Inf64`, with or without a minus sign, using `==`, `!=`, `===` or `!==`. The report is on the infinite value.

## Examples

**Bad style:**

```julia
is_unbounded(value) = value == Inf || value == -Inf
```

**Good style:**

```julia
is_unbounded(value) = isinf(value)
```

## Notes

- See also `do-not-set-variables-to-inf`.
