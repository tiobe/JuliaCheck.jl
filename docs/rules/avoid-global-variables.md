# `avoid-global-variables`

Avoid global variables when possible.

Severity: 3

## Goal

A global variable can be changed from anywhere, which makes a program harder to understand and test. The compiler also cannot rely on its type, so code that uses it is slower. Pass values as arguments, or make the global a constant.

## What is reported

- A global variable that is not a constant: an assignment or a typed declaration at the top level of a file or a module, or a `global` declaration in a function, except for the two cases below that other rules report.
- Each variable is reported once. Constants (`const`) are not reported.
- A global that a function creates, with `global NAME = value` for a name that the module does not have, is not reported here. The rule `do-not-create-global-variables-in-functions` reports it, so that every global is reported by one of the two rules and not by both.
- A `global` declaration of a global that the module has, in a function that does not assign it, as `global counter` in a function that only reads `counter`, is not reported here either. The rule `no-global-in-functions-unless-changed` reports it. A declaration of a name that the file does not define at its level stays with this rule, as the rule `no-global-in-functions-unless-changed` cannot tell whether the declaration is needed.
- An assignment to a field or an element, like `settings.count = 1` or `table[1] = 2`, declares no global and is not reported: it changes what is in a variable.
- A parametric type alias, like `Numbers{T} = Vector{T}`, is a constant, as Julia makes it one without `const`.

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

- `do-not-create-global-variables-in-functions` reports the globals that a function creates, and `no-global-in-functions-unless-changed` the declarations of globals that a function does not assign.
- `global-variables-upper-snake-case`, `location-of-global-variables`, `prefer-const-variables-over-non-const-global-variables` and `global-non-const-variables-should-have-type-annotations` apply to the globals that remain.
