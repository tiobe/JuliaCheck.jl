# `avoid-global-variables`

Avoid global variables when possible.

Severity: 3

## Goal

A global variable can be changed from anywhere, which makes a program harder to understand and test. The compiler also cannot rely on its type, so code that uses it is slower. Pass values as arguments, or make the global a constant.

## What is reported

- A global variable that is not a constant: an assignment or a typed declaration at the top level of a file or a module, or a `global` declaration in a function that is about a global that the module has.
- Each variable is reported once. Constants (`const`) are not reported.
- A global that a function creates, with `global NAME = value` for a name that the module does not have, is not reported here. The rule `do-not-create-global-variables-in-functions` reports it, so that every global is reported by one of the two rules and not by both.

## Examples

**Bad style:**

```julia
counter = 0

function increase()
    global counter += 1
    return nothing
end
```

**Good style:**

```julia
const MAX_ITEMS = 10

function increase(counter::Int)::Int
    return counter + 1
end
```

## Notes

- `do-not-create-global-variables-in-functions` reports the globals that a function creates.
- `global-variables-upper-snake-case`, `location-of-global-variables`, `prefer-const-variables-over-non-const-global-variables` and `global-non-const-variables-should-have-type-annotations` apply to the globals that remain.
