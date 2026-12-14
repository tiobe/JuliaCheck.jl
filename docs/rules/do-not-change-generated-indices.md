# `do-not-change-generated-indices`

Do not change generated indices.

Severity: 5

## Goal

In a loop like `for i in 1:n` or `for (i, x) in enumerate(xs)`, Julia generates the index for each iteration. Assigning to it in the body is confusing, because the next iteration continues with the generated value and not with the assigned one. Use another variable for the changed value.

## What is reported

- An assignment to the loop variable inside the body of a `for` loop that iterates over a range (`1:n`), `eachindex`, `enumerate` or `axes`.
- Assignments inside an `if`, `for`, `while` or `try` in the body are found as well.

## Examples

**Bad style:**

```julia
for (index, name) in enumerate(names)
    index = 1
    println(index, name)
end
```

**Good style:**

```julia
for (index, name) in enumerate(names)
    first_index = 1
    println(first_index, index, name)
end
```
