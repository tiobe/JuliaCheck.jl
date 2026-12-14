# `struct-members-are-in-lower-snake-case`

Struct members should be in "lower_snake_case".

Severity: 8

## Goal

One naming style for the fields of a struct makes code easier to read, and it matches the style of the Julia standard library: words in lower case, separated by underscores.

## What is reported

- A field of a struct with an uppercase letter in its name. The report is on the name of the field.
- Constructors inside the struct are not fields, and are not reported.

## Examples

**Bad style:**

```julia
struct Measurement
    NominalPosition::Float64
    IntrafieldPosition::Float64
end
```

**Good style:**

```julia
struct Measurement
    nominal_position::Float64
    intrafield_position::Float64
end
```

## Notes

- See also `type-names-upper-camel-case`.
