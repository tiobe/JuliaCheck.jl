# `whitespace-around-subtype-operator`

Incorrect spacing around <:, the subtype operator.

Severity: 8

## Goal

The subtype operator `<:`, with a type on each side, as in `struct Circle <: AbstractShape`, is a binary operator like `+`, and a single space on each side separates the two types. A uniform spacing makes subtype declarations and constraints easy to read.

## What is reported

- An infix `<:`, like `struct A <: B`, `{T <: Real}`, `where T <: Number` or `Int <: Number`, that does not have exactly one space before and after it. This includes no space, more than one space, and a tab. The report covers the operator and the whitespace that is wrong.
- In a chain like `Int <: T <: Number`, each operator is checked.
- Not reported:
  - Whitespace that contains a line break: a `<:` at the end or at the start of a line is not checked.
  - A unary `<:`, without a type on its left, as in `Vector{<:Number}`. Its spacing is the subject of [`no-whitespace-around-type-operators`](no-whitespace-around-type-operators.md).
  - The operator used as a function, like `(<:)(Int, Number)`, and a `<:` in a string or a comment.
  - The operator `>:`.

## Examples

**Bad style:**

```julia
abstract type AbstractShape end

struct Circle<:AbstractShape end
struct Square <:AbstractShape end

struct Box{T<:Real} end

function weigh(item::T) where T<: Number
    return item
end

println(Int<:Number)
```

**Good style:**

```julia
abstract type AbstractShape end

struct Circle <: AbstractShape end
struct Square <: AbstractShape end

struct Box{T <: Real} end

function weigh(item::T) where T <: Number
    return item
end

println(Int <: Number)

function limit(shapes::Vector{<:AbstractShape})
    return length(shapes)
end

function pair(values::Dict{<:Number, <:AbstractString})
    return length(values)
end
```
