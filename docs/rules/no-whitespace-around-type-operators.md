# `no-whitespace-around-type-operators`

Do not add whitespace around type operators.

Severity: 7

## Goal

A type annotation reads as one unit with the name it belongs to. Whitespace around the type operators `::`, `<:` and `>:` breaks that unit apart.

## What is reported

- Whitespace around `::` in a type annotation or a type assertion, like `x :: Int`.
- Whitespace after a `<:`, `>:` or `::` that has no left operand, like `Vector{<: Number}`.
- Whitespace in front of such an operator, after an opening bracket, like `Vector{ <:Number}`.
- Not reported: other whitespace in front of such an operator, like the space in `Dict{<:Number, <:String}` or `return <:Number`, and a line break with the indentation of the next line.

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
