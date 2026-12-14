# `module-import-location`

Packages should be imported after the module keyword.

Severity: 9

## Goal

The packages a module depends on are part of its interface. Listing them at the top of the module, right after the `module` line, shows its dependencies at a glance.

## What is reported

- An `import` or `using` that comes after code. Imports after an `include` are fine, as long as no other code comes before them.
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
