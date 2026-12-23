# `module-export-location`

Exports should be implemented after the include instructions.

Severity: 9

## Goal

The exports of a module are its public interface. Keeping them together, after the imports and includes and before the code, lets a reader see the interface of a module without reading the code.

## What is reported

- An `export` that comes after code, that is, after anything other than an `import`, a `using`, an `include`, a `public` statement or another `export`.
  A `public` statement is part of the interface too.

## Examples

**Bad style:**

```julia
module Shapes

using Statistics

area(side::Float64)::Float64 = side^2

export area

end # module Shapes
```

**Good style:**

```julia
module Shapes

using Statistics

export area

area(side::Float64)::Float64 = side^2

end # module Shapes
```
