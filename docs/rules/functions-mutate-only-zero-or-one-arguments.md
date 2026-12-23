# `functions-mutate-only-zero-or-one-arguments`

Functions should change only one or zero argument(s).

Severity: 3

## Goal

A function that changes several of its arguments has effects that are hard to see at the call site. Only the first argument of a function, the one that is mutated by convention, may be changed.

## What is reported

- A function that changes an argument other than the first one. The report is on that argument, and the message names it.
- A change is an assignment to the argument, to one of its elements or fields, a broadcast assignment, or a call of a function whose name ends with `!` that changes the argument: its first argument, but the second one for `lmul!(A, B)` and `ldiv!(A, B)`.

## Examples

**Bad style:**

```julia
function copy_first!(destination::Vector{Int}, source::Vector{Int})::Nothing
    destination[1] = source[1]
    source[1] = 0
    return nothing
end
```

**Good style:**

```julia
function copy_first!(destination::Vector{Int}, source::Vector{Int})::Nothing
    destination[1] = source[1]
    return nothing
end
```

## Notes

- See also `exclamation-mark-in-function-identifier-if-mutating`.
