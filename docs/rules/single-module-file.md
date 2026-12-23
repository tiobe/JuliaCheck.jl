# `single-module-file`

Single module per file.

Severity: 5

## Goal

A file with one module is easy to find and to reason about: the name of the module tells which file it is in, and everything in the file belongs to it. Submodules are fine, as long as they are inside the module of the file.

## What is reported

- A top-level module with a name that is not the name of its file, without the `.jl`. The message gives the name of the file.
  The file name may also be the module name in lowercase, like `precompilation.jl` for
  `module Precompilation`. Any other difference in case is reported.
- A second module at the top level of a file. The message asks to move it inside the first module, or into a file of its own.

## Examples

**Bad style:** <!-- file: Shapes.jl -->

```julia
module Shapes
end # module Shapes

module Colors
end # module Colors
```

**Good style:** <!-- file: Shapes.jl -->

```julia
module Shapes

module Colors
end # module Colors

end # module Shapes
```

## Notes

- The examples are checked as files named `Shapes.jl`.
