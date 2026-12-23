# `module-single-import-line`

The list of packages should be in alphabetical order.

Severity: 9

## Goal

Importing one package per line, in alphabetical order, makes the list of dependencies easy to scan and to compare, and avoids merge conflicts when a package is added.

## What is reported

- An `import` or `using` that names several packages, like `using A, B`. The message asks for one package per line.
- A list of imported packages that is not in alphabetical order, ignoring case and accents. This is reported once for each module, on the first line that is out of order.
- Modules that are defined inside the module, imported with one leading dot like `using .Shapes`, are a list of their own: they cannot be imported before their definition, so they are not sorted with the packages. A path with more dots, like `using ..Shapes`, is sorted with the packages.
- A list of `include` statements that is not in alphabetical order is reported once for each module as well.

## Examples

**Bad style:**

```julia
module Shapes

using Statistics
using LinearAlgebra, Random

end # module Shapes
```

**Good style:**

```julia
module Shapes

using LinearAlgebra
using Random
using Statistics

end # module Shapes
```
