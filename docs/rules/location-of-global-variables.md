# `location-of-global-variables`

Global variables should be placed at the top of a module or file.

Severity: 7

## Goal

A reader looks for the constants and settings of a module at its top, before the code that uses them. Putting all globals together, before the functions, makes them easy to find and to review.

## What is reported

- A global declaration, like `const MAX_ITEMS = 10`, at the top level of a module or a file, that comes after code other than `import`, `using`, `export` and other global declarations.
- A type alias that names a type that the file declares, like `const Points = Vector{Point}` after `struct Point ... end`, is not reported: it is not a variable, and it cannot be placed above the declaration that it uses. A type alias that uses only the types of Julia, like `const Numbers = Vector{Int}`, can be at the top, and is reported as any other global.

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
