# `use-eachindex-to-iterate-indices`

Use eachindex() instead of a constructed range for iteration over a collection.

Severity: 5

## Goal

A loop over `1:n` or `1:length(values)` that uses the loop variable as an index assumes that the collection starts at 1, and does not work for arrays with other indexing. `eachindex` is correct for every kind of array, and often faster.

## What is reported

- A `for` loop over a range whose loop variable is used to index a collection in the body, like `values[index]`. It is reported once for each loop, on the range, and the message names the collection.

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
