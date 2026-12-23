# `avoid-resizing-arrays-and-vectors-after-initialization`

Avoid resizing arrays and vectors after initialization.

Severity: 8

## Goal

Growing or shrinking an array moves its data in memory and allocates, which is slow and makes timing hard to predict. Allocate an array with its final size, fill it, and use a comprehension or `map` where possible.

## What is reported

- A call of one of the functions that change the size of a collection: `push!`, `pushfirst!`, `pop!`, `popfirst!`, `popat!`, `append!`, `prepend!`, `insert!`, `deleteat!`, `splice!`, `empty!` and `resize!`. The name can be written with its module, as in `Base.push!(values, 1)`. The argument can be any expression, as in `push!(stack.items, 1)` and `push!(rows[i], 1)`.
- The definition of a method, like `Base.push!(stack::Stack, item) = ...`, is not a call, and is not reported.

## Examples

**Bad style:**

```julia
values = []
for i in 1:10
    push!(values, i^2)
end
```

**Good style:**

```julia
values = Vector{Int}(undef, 10)
for i in 1:10
    values[i] = i^2
end

squares = [i^2 for i in 1:10]
```

## Notes

- The rule goes by the name of the function, not by the type of its argument, so `push!(set, x)` on a `Set` is reported as well.
