# `global-non-const-variables-should-have-type-annotations`

Global non-const variables should have type annotations.

Severity: 6

## Goal

The type of a global variable can change at any time, so the compiler cannot assume it, and code that uses the global is slow. A type annotation fixes the type of the variable and lets Julia generate fast code.

## What is reported

- A global variable that is not a constant and has no type annotation: an assignment at the top level of a file or a module, or a `global` declaration in a function. The message names the variable.

## Examples

**Bad style:**

```julia
counter = 0

function reset()
    global total = 0.0
    return nothing
end
```

**Good style:**

```julia
counter::Int = 0

function reset()
    global total::Float64 = 0.0
    return nothing
end
```

## Notes

- The best fix is often a `const`, see `prefer-const-variables-over-non-const-global-variables`.
