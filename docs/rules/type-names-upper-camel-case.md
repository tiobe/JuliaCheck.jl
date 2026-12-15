# `type-names-upper-camel-case`

Type names should be in "UpperCamelCase".

Severity: 3

## Goal

Julia code names types in UpperCamelCase, like `AbstractString` and `OrderedDict`. One style lets a reader tell a type from a variable or a function at a glance.

## What is reported

- A `struct` or an `abstract type` with a name that does not start with a capital letter, has an underscore or a space, or has two capital letters in a row. The report is on the name.

## Examples

**Bad style:**

```julia
struct my_point
    x::Int
end

abstract type AbstractXMLNode end
```

**Good style:**

```julia
struct MyPoint
    x::Int
end

abstract type AbstractXmlNode end
```

## Notes

- A name in which a word boundary is missing, like `Mystruct`, cannot be detected.
- See also `module-name-casing` and `prefix-of-abstract-type-names`.
