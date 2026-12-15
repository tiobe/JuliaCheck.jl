# `indentation-of-modules`

Do not indent top level module body, do indent submodules.

Severity: 7

## Goal

The body of a file is usually a single module, and indenting everything in it wastes a level of indentation on every line. A submodule is different, because there the indentation shows what belongs to it.

## What is reported

- The contents of the top level module of a file, which must not be indented.
- The contents of a submodule, which must be indented by four spaces for each level of nesting.
- The message gives the expected and the found width.

## Examples

**Bad style:**

```julia
module Outer
    value = 1
end
```

**Good style:**

```julia
module Outer

value = 1

module Inner
    value = 2
end

end
```
