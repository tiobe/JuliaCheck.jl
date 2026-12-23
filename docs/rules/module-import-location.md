# `module-import-location`

Packages should be imported after the module keyword.

Severity: 9

## Goal

The packages a module depends on are part of its interface. Listing them at the top of the module, right after the `module` line, shows its dependencies at a glance.

## What is reported

- An `import` or `using` that comes after code. Imports after an `include` are fine, as long as no other code comes before them.
- A `using .X` or `import .X` is fine after the `module X` or the `include` that defines `X`,
  as it cannot move above that code. An included file is taken to define a module with the
  name of the file, like `X` for `include("X.jl")`. This does not hold for a statement that
  also names another module, like `using Statistics, .X`.
- The message asks to move the import to the top of the module, before any actual code.

## Examples

**Bad style:**

```julia
module Shapes

area(side::Float64)::Float64 = side^2

using Statistics

end # module Shapes
```

**Good style:**

```julia
module Shapes

using Statistics

area(side::Float64)::Float64 = side^2

end # module Shapes
```
