# `avoid-complicated-boolean-expressions`

Limit the number of boolean operators to two per boolean expression.

Severity: 4

## Goal

A boolean expression that chains many `&&` and `||` operators is hard to read and easy to get wrong. Limiting the number of operators per expression keeps each condition easy to understand; give intermediate results a name instead.

## What is reported

- A boolean expression that combines more than two of the operators `&&` and `||`. The report is on the first operator that is one too many.
- The operators of one expression are the ones that are operands of each other, so `(a || b) && (c || d)` counts three. Parentheses do not change the count.
- A boolean expression inside a call or an index is an expression of its own, so `f(a && b && c) || d` is fine.

## Examples

**Bad style:**

```julia
is_valid = is_set && is_ready && is_enabled && is_visible
is_valid = (is_set || is_ready) && (is_enabled || is_visible)
```

**Good style:**

```julia
is_valid = is_set && is_ready && is_enabled
is_valid = (is_set || is_ready) && is_enabled
is_active = is_enabled && is_visible
is_valid = is_set && is_ready && is_active
```
