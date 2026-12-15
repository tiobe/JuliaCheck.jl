# `short-hand-function-too-complicated`

Short-hand notation with concise functions.

Severity: 3

## Goal

The short form `f(x) = ...` is made for a function that is a single, simple expression. When the expression is long or has several levels, the long form with `function` and `end` is easier to read and to change.

## What is reported

- A function in the short form whose definition is longer than 92 characters, or nearly that long and has a deep or large expression as its body. The report is on the body.

## Examples

**Bad style:**

```julia
get_specific_numbers()::Vector{Int64} = sort([abs((rand(Int64)) % 5) for i::Int64 in range(1, 5)])
```

**Good style:**

```julia
function get_specific_numbers()::Vector{Int64}
    numbers = rand(Int64, 5)
    return sort([abs(number % 5) for number in numbers])
end

double(number::Int)::Int = 2 * number
```

## Notes

- See also `long-form-functions-have-a-terminating-return-statement` and `line-length-limit`.
