# `prefix-of-abstract-type-names`

Abstract type names should be prefixed by "Abstract".

Severity: 4

## Goal

A name that starts with `Abstract` tells a reader that a type cannot be instantiated and is meant to be subtyped. It is the convention of Julia's own libraries, like `AbstractArray` and `AbstractString`.

## What is reported

- An `abstract type` with a name that does not start with `Abstract`. The report is on the name.

## Examples

**Bad style:**

```julia
abstract type Shape end
abstract type abstractColor end
```

**Good style:**

```julia
abstract type AbstractShape end
abstract type AbstractColor end
```

## Notes

- See also `type-names-upper-camel-case`.
