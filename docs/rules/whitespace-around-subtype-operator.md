# `whitespace-around-subtype-operator`

Incorrect spacing around <:, the subtype operator.

Severity: 8

## Goal

The subtype operator `<:` is written in two ways, and each has its own spacing. With a type on each side, as in `struct Circle <: AbstractShape`, it is a binary operator like `+`, and a single space on each side separates the two types. Without a type on its left, as in `Vector{<:Number}`, it forms one unit with the type it constrains, and whitespace would break that unit apart. A uniform spacing makes subtype declarations and constraints easy to read.

## What is reported

- An infix `<:`, like `struct A <: B`, `{T <: Real}`, `where T <: Number` or `Int <: Number`, that does not have exactly one space before and after it. This includes no space, more than one space, and a tab. The report covers the operator and the whitespace that is wrong.
- A unary `<:`, like `Vector{<:Number}`, that has whitespace before or after it, as in `Vector{ <:Number}` or `Vector{<: Number}`. The report covers the operator and the whitespace that is wrong. This is also reported by `no-whitespace-around-type-operators`.
- In a chain like `Int <: T <: Number`, each operator is checked.
- Not reported:
  - Whitespace that contains a line break: a `<:` at the end or at the start of a line is not checked.
  - The space after a comma before a unary `<:`, as in `Dict{<:Number, <:String}`. The spacing of commas is the subject of `single-space-after-commas-and-semicolons`.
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

**Bad style:**

```julia
function limit(shapes::Vector{<: AbstractShape})
    return length(shapes)
end

function first_shape(shapes::Vector{ <:AbstractShape})
    return first(shapes)
end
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
