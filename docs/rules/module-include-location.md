# `module-include-location`

The list of included files should be after the list of imported packages.

Severity: 9

## Goal

A module should list the packages it uses first and the files it includes after them, so that its dependencies are in one place and in a fixed order.

## What is reported

- An `import` or `using` that comes after an `include`, unless it imports the module that the preceding `include` defines (`include("Sub.jl")` followed by `import .Sub`).

## Examples

**Bad style:**

```julia
module Shapes

include("Helpers.jl")

using Statistics

end # module Shapes
```

**Good style:**

```julia
module Shapes

using Statistics

include("Helpers.jl")
import .Helpers

end # module Shapes
```
