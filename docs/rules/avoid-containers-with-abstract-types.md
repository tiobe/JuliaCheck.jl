# `avoid-containers-with-abstract-types`

Avoid containers with abstract types.

Severity: 6

## Goal

A container whose element type is abstract cannot store its elements in a compact, uniform layout, and the compiler cannot infer the type of what is read from it. Using a concrete element type lets Julia generate fast code and use less memory.

## What is reported

- A container created in an assignment with an abstract number type as its element type: `Number`, `Real`, `AbstractFloat`, `Integer`, `Signed`, `Unsigned` or `AbstractIrrational`.
- Nested containers are looked at too, as in `Array{Array{Number}}`.

## Examples

**Bad style:**

```julia
values = Real[1.0, 2, 3]
unique_values = Set{AbstractFloat}([1.0, 2.0])
rows = Array{Number}[]
```

**Good style:**

```julia
values = [1.0, 2, 3]
integer_values = Int[1, 2, 3]
unique_values = Set{Float64}([1.0, 2.0])
rows = Array{Int}[]
```

## Notes

- Only the abstract number types listed above are known. Other abstract types, like `Any` or a type of your own, are not reported, because JuliaCheck does not know the types of a program.
