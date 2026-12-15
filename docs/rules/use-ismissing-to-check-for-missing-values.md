# `use-ismissing-to-check-for-missing-values`

Use ismissing to check for missing values.

Severity: 3

## Goal

A comparison with `missing` using `==` gives `missing`, not `true` or `false`, so it cannot be used in a condition. `ismissing` gives the answer that is meant.

## What is reported

- A comparison with `missing` using `==`, `!=`, `===` or `!==`. The report is on `missing`.

## Examples

**Bad style:**

```julia
if value === missing
    println("no value")
end
```

**Good style:**

```julia
if ismissing(value)
    println("no value")
end
```
