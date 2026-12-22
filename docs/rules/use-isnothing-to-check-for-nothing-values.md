# `use-isnothing-to-check-for-nothing-values`

Use isnothing to check variables for nothing.

Severity: 3

## Goal

`isnothing(value)` says what is meant, and it reads the same way for every check. It also works in a place where a function is expected, like `filter(!isnothing, values)`.

## What is reported

- A comparison with `nothing` using `==` or `!=`, with `nothing` on either side. The report is on `nothing`.
- A comparison with the type `Nothing`, like `typeof(value) == Nothing`, is not reported.
- A comparison using `===` or `!==`, like `value === nothing`, is not reported: it compares identity, so it is safe.

## Examples

**Bad style:**

```julia
if value == nothing
    println("no value")
end

if nothing != value
    println("a value")
end
```

**Good style:**

```julia
if isnothing(value)
    println("no value")
end

if !isnothing(value)
    println("a value")
end
```
