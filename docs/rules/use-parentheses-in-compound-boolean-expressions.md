# `use-parentheses-in-compound-boolean-expressions`

Use parentheses to clarify boolean expressions.

Severity: 4

## Goal

In Julia `&&` binds tighter than `||`, which is easy to forget, and a source of bugs. Parentheses show how an expression is meant, and leave nothing to remember.

## What is reported

- An operand of `&&` or `||` that is a boolean expression with the other operator, like the `a && b` in `a && b || c`, when it is not between parentheses. The report is on that operand.
- A chain with one operator, like `a || b || c`, needs no parentheses.
- Parentheses go around the mixed operand, not around the whole expression: `(a && b || c)` is reported, `((a && b) || c)` is not.

## Examples

**Bad style:**

```julia
is_valid = is_set && is_ready || is_forced
```

**Good style:**

```julia
is_valid = (is_set && is_ready) || is_forced
is_done = is_set || is_ready || is_forced
```

## Notes

- See also `avoid-complicated-boolean-expressions`.
