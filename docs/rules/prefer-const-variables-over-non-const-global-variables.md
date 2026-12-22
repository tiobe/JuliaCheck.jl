# `prefer-const-variables-over-non-const-global-variables`

Prefer const variables over non-const global variables.

Severity: 3

## Goal

A global that is not a constant can change type at any time, so the compiler cannot optimize the code that uses it. A `const` global has a fixed type, and its value does not change by accident.

## What is reported

- A global variable that is assigned in global scope without `const`. The message names the variable.
- Assignments to a field (`settings.timeout = 3`) or an element (`values[1] = 3`) of a global, and the values of an `@enum`, are not reported.
- An assignment to a field or an element, like `settings.count = 1` or `table[1] = 2`, declares no global and is not reported: it changes what is in a variable.
- A parametric type alias, like `Numbers{T} = Vector{T}`, is a constant, as Julia makes it one without `const`.

## Examples

**Bad style:**

```julia
max_items = 10
retries, timeout = 3, 30
```

**Good style:**

```julia
const MAX_ITEMS = 10
const RETRIES, TIMEOUT = 3, 30
```

## Notes

- See also `avoid-global-variables`, `global-variables-upper-snake-case` and `global-non-const-variables-should-have-type-annotations`.
