# `no-whitespace-around-type-operators`

Do not add whitespace around type operators.

Severity: 7

## Goal

A type annotation reads as one unit with the name it belongs to. Whitespace around the type operators `::`, `<:` and `>:` breaks that unit apart.

## What is reported

- Whitespace around `::` in a type annotation or a type assertion, like `x :: Int`.
- Whitespace after a `<:` or `>:` that has no left operand, like `Vector{ <: Number}`.
- Not reported: the whitespace after a comma, a line break included, in front of such an operator, like the one in `Dict{<:Number, <:String}`. It is the spacing of the comma, not of the operator.

## Examples

**Bad style:**

```julia
function double(value :: Int) :: Int
    return 2 * value
end

function total(values::Vector{ <: Number})::Number
    return sum(values)
end
```

**Good style:**

```julia
function double(value::Int)::Int
    return 2 * value
end

function total(values::Vector{<:Number})::Number
    return sum(values)
end

function count_pairs(pairs::Dict{<:Number, <:AbstractString})::Int
    return length(pairs)
end
```
