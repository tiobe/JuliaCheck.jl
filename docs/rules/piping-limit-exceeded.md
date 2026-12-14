# `piping-limit-exceeded`

Limit the number of function chaining operators to two per expression.

Severity: 3

## Goal

A long chain of pipes is hard to read and to debug, because there is no place to look at an intermediate result. A pipe is also not needed to pass a plain value to a function, where a call is clearer. Limit the chain, and give an intermediate result a name.

## What is reported

- A chain of more than two pipe operators (`|>` and `.|>` together). The report is on the first operator that is one too many.
- A pipe that starts with a value, like `data |> sort` or `[3, 1, 2] .|> sqrt`: it passes a plain value to a function. Start with a function call, or pass the value as an argument. The report is on the first operator.

## Examples

**Bad style:**

```julia
cleaned = clean(data) |> parse_data |> validate |> store

sorted = data |> sort
```

**Good style:**

```julia
validated = clean(data) |> parse_data |> validate
store(validated)

sorted = sort(data)
```
