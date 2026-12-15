# `module-single-export-line`

The list of exports should contain one identifier per line, in alphabetical order.

Severity: 9

## Goal

The exports of a module are its public interface. With one identifier per line, in alphabetical order, the interface is easy to scan and to compare, a name that is added or removed shows as a single line in a diff, and two people adding names are less likely to conflict.

## What is reported

- A line of `export` statements that holds more than one identifier, like `export b, a` or `export a; export b`. The message asks for one identifier per line, and the report covers the identifiers that follow the first one on the line, which are the ones to move.
- An exported identifier that is not in alphabetical order, ignoring case and accents. The `export` statements of a module count as a single list, so the order is checked across them. This is reported once for each module, on the first identifier that is out of order. A nested module has a list of its own.

A few details about the names:

- A macro is ordered by its name without the `@`, so `@time` goes among the names that start with `t`.
- `var"a b"` is ordered by what is between the quotes.
- An interpolation, like `$name`, has no name to order, since its value is only known when the code runs. It is left out of the order, but it still counts as an identifier on its line.

Only the `export` statements in the body of the module are checked, as in the other `module-*` rules. An `export` inside an `if`, a `begin` block or a `@static if` is not.

## Examples

**Bad style:**

```julia
module Shapes

export perimeter, area

end # module Shapes
```

**Good style:**

```julia
module Shapes

export
    area,
    perimeter

end # module Shapes
```
