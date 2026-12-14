# `module-end-comment`

The end statement of a module should have a comment with the module name.

Severity: 9

## Goal

The `end` of a module can be far away from its `module` line, and many files close several modules. A comment with the name of the module after the `end` shows which module it closes.

## What is reported

- The `end` of a module without a comment on the same line. The message is "Missing end module comment".
- A comment that does not contain the name of the module. Both `# module Name` and `# Name` are accepted.

## Examples

**Bad style:**

```julia
module Shapes

const SIDES = 4

end
```

**Good style:**

```julia
module Shapes

const SIDES = 4

end # module Shapes
```
