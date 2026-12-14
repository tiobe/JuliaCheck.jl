# `too-many-types-in-unions`

Too many types in Unions.

Severity: 6

## Goal

A `Union` of many types means a value can be one of many things, and every use of it has to deal with all of them. It is also slow, because Julia stops optimizing a union with more than a few types. Use an abstract type, or rethink the design, when a union grows.

## What is reported

- A `Union{...}` with more than four types. The message gives the number of types.

## Examples

**Bad style:**

```julia
const ReturnTypes = Union{Nothing, String, Int32, Int64, Float64}
```

**Good style:**

```julia
const ReturnTypes = Union{Nothing, String, Int64, Float64}
```
