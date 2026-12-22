# `short-hand-function-too-complicated`

Short-hand notation with concise functions.

Severity: 3

## Goal

The short form `f(x) = ...` is made for a function that is a single, simple expression. When the expression is long or has several levels, the long form with `function` and `end` is easier to read and to change.

## What is reported

- A function in the short form with a line that is longer than the line length limit, or with a line that is nearly that long (more than 90% of it) and a deep or large expression as its body. The report is on the body.
- A definition over several lines is measured by its longest line. A line is counted from its start, so with its indentation, to where it or the definition ends: a comment after the definition does not count.

## Options

> **This rule has no options of its own. It uses the `max_line_length` option of another rule, [`line-length-limit`](line-length-limit.md).**

- The limit is 92 characters unless `line-length-limit:max_line_length` is set, on the command line or in a [configuration file](../../README.md#configuration-file). Changing it changes both rules.
- `line-length-limit` does not have to run for this: `--enable short-hand-function-too-complicated --option line-length-limit:max_line_length=100` checks only this rule, with a limit of 100.
- Setting `short-hand-function-too-complicated:max_line_length` is an error.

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
