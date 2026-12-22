# `global-non-const-variables-should-have-type-annotations`

Global non-const variables should have type annotations.

Severity: 6

## Goal

The type of a global variable can change at any time, so the compiler cannot assume it, and code that uses the global is slow. A type annotation fixes the type of the variable and lets Julia generate fast code.

## What is reported

- A global variable that is not a constant and has no type annotation: an assignment, or a `global` statement, at the top level of a file or a module. The message names the variable.
- A statement that declares several variables, like `a, b = 1, 2` or `global a, b`, gets one report for each name that has no type annotation. So does a chain, like `a = b = 1`.
- A `global` statement in a function is not reported. The annotation belongs to the declaration at the top level, where the variable is created, and the function only changes it. A variable that a function creates is reported by `do-not-create-global-variables-in-functions`.
- An assignment to a field or an element, like `settings.count = 1` or `table[1] = 2`, declares no global and is not reported: it changes what is in a variable.
- A parametric type alias, like `Numbers{T} = Vector{T}`, is a constant, as Julia makes it one without `const`.

## Examples

**Bad style:**

```julia
counter = 0
total = 0.0

function reset()
    global total = 0.0
    return nothing
end
```

**Good style:**

```julia
counter::Int = 0
total::Float64 = 0.0

function reset()
    global total = 0.0
    return nothing
end
```

## Notes

- The best fix is often a `const`, see `prefer-const-variables-over-non-const-global-variables`.
- `do-not-create-global-variables-in-functions` reports the globals that a function creates.
