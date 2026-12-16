# `global-variables-upper-snake-case`

Casing of globals.

Severity: 3

## Goal

Writing global variables in UPPER_SNAKE_CASE makes them stand out from local variables, so that a reader sees at once that a value comes from outside the function.

## What is reported

- A global variable with a name that is not made only of uppercase letters, digits and underscores. The report is on the declaration of the variable, once, and not on the assignments that follow.
- Local variables, fields (`object.field = 1`) and elements (`dictionary["a"] = 1`) are not reported.
- A keyword argument of a call, like `make(widget_label = "x")`, or of a signature, is not a variable: it is not reported, and it does not count as the declaration of a variable with the same name.
- A named union, like `const MyUnion = Union{Int, Missing}`, is not reported: it is a type, and `unions-upper-camel-case` applies to it. Other type aliases, like `const IntVector = Vector{Int}`, are reported.

## Examples

**Bad style:**

```julia
max_items = 10
const default_name = "unknown"
```

**Good style:**

```julia
MAX_ITEMS = 10
const DEFAULT_NAME = "unknown"

function count_items()
    item_count = 0
    return item_count
end
```
