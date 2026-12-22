# `no-global-keyword-in-global-scope`

The keyword 'global' should not be used in global scope.

Severity: 8

## Goal

A variable that is assigned in global scope is a global variable already. The keyword `global` there adds nothing, and it suggests that the code is somewhere else than it is.

## What is reported

- The keyword `global` in global scope: at the top level of a file or a module, and also inside `begin`, `if` and boolean expressions there, which do not open a scope, and in the macro calls that have none, like `@static`, `@inbounds` and `@time`. Any other macro is taken to open one. It is reported with `const` as well, in `global const X = 1` and in `const global X = 1`.
- Inside a function, or in a `for` or `while` loop, the keyword is needed to assign to a global variable, and it is not reported.

## Examples

**Bad style:**

```julia
global MAX_ITEMS = 10
global const DEFAULT_NAME = "unknown"
```

**Good style:**

```julia
MAX_ITEMS = 10
const DEFAULT_NAME = "unknown"

function reset()::Nothing
    global MAX_ITEMS = 10
    return nothing
end
```
