# `use-eachindex-to-iterate-indices`

Use eachindex() instead of a constructed range for iteration over a collection.

Severity: 5

## Goal

A loop over `1:length(values)` that uses the loop variable as an index assumes that the collection starts at 1, and does not work for arrays with other indexing. `eachindex` is correct for every kind of array, and often faster.

## What is reported

- A `for` loop over a range from 1 to `length(x)`, `lastindex(x)` or `size(x, d)`, without a step, whose loop variable is used to index a collection in the body, like `values[index]`. It is reported once for each such range, on the range, also for the second and later ones of a loop like `for i in 1:length(a), j in 1:length(b)`. The message names `x`, and suggests `axes` for `size(x, d)`.
- Other ranges, like `2:length(x)`, `1:2:length(x)`, `1:length(x)-1` or `1:n`, are not reported, as `eachindex` cannot replace them or it is not known what they cover.

## Examples

**Bad style:**

```julia
for index in 1:length(weights)
    println(weights[index])
end
```

**Good style:**

```julia
for index in eachindex(weights)
    println(weights[index])
end

for step in 1:3
    println("step ", step)
end
```
