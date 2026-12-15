# `location-of-global-variables`

Global variables should be placed at the top of a module or file.

Severity: 7

## Goal

A reader looks for the constants and settings of a module at its top, before the code that uses them. Putting all globals together, before the functions, makes them easy to find and to review.

## What is reported

- A global declaration, like `const MAX_ITEMS = 10`, at the top level of a module or a file, that comes after code other than `import`, `using`, `export` and other global declarations.

## Examples

**Bad style:**

```julia
module Inventory

function count_items()::Int
    return MAX_ITEMS
end

const MAX_ITEMS = 10

end # module Inventory
```

**Good style:**

```julia
module Inventory

const MAX_ITEMS = 10

function count_items()::Int
    return MAX_ITEMS
end

end # module Inventory
```
