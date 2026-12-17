# `avoid-containers-with-abstract-types`

Avoid containers with abstract types.

Severity: 6

## Goal

A container whose element type is abstract cannot store its elements in a compact, uniform layout, and the compiler cannot infer the type of what is read from it. Using a concrete element type lets Julia generate fast code and use less memory.

## What is reported

- A container created in an assignment with an abstract number type as one of its type parameters: `Number`, `Real`, `AbstractFloat`, `Integer`, `Signed`, `Unsigned` or `AbstractIrrational`.
- Every type parameter is looked at, not only the first one: the value type of a `Dict{String, Real}` is reported, and so is the `Integer` of a `Vector{NTuple{2, Integer}}`.
- Nested containers are looked at too, as in `Array{Array{Number}}`.

## Examples

**Bad style:**

```julia
values = Real[1.0, 2, 3]
unique_values = Set{AbstractFloat}([1.0, 2.0])
rows = Array{Number}[]
scores = Dict{String, Real}()
```

**Good style:**

```julia
values = [1.0, 2, 3]
integer_values = Int[1, 2, 3]
unique_values = Set{Float64}([1.0, 2.0])
rows = Array{Int}[]
scores = Dict{String, Float64}()
const INTEGER_OR_NOTHING = Union{Integer, Nothing}
converted = Integer(2.0)
```

## Notes

- Only the abstract number types listed above are known. Other abstract types, like `Any` or a type of your own, are not reported, because JuliaCheck does not know the types of a program.
- A `Union`, a tuple or a named tuple type that is the whole right-hand side of an assignment is not reported: `const DimOrInd = Union{Integer, Colon}` and `const POINT = Tuple{Real, Real}` are types to use in signatures, and they hold no elements. Inside another container the same types are looked at: `Vector{Union{Real, Nothing}}()` is reported.
- Calling an abstract type, as in `Integer(2.0)`, converts a value and is not reported: it does not create a container.
