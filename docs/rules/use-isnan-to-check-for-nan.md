# `use-isnan-to-check-for-nan`

Use isnan to check for not-a-number values.

Severity: 3

## Goal

`NaN` is not equal to anything, not even to itself, so `value == NaN` is always `false`. `isnan` gives the answer that is meant.

## What is reported

- A comparison with `NaN`, `NaN16`, `NaN32` or `NaN64` using `==`, `!=`, `===` or `!==`. The report is on the `NaN` value.

## Examples

**Bad style:**

```julia
if value == NaN
    println("not a number")
end
```

**Good style:**

```julia
if isnan(value)
    println("not a number")
end
```

## Notes

- See also `do-not-set-variables-to-nan`.
