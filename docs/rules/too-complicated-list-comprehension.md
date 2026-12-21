# `too-complicated-list-comprehension`

Use another loop for this complicated list comprehension.

Severity: 5

## Goal

A list comprehension is a good way to write a simple loop: one variable, perhaps a condition. When it takes apart a tuple of three values, or has a `for` for each of three variables, the reader has to keep track of which variable comes from which collection, and the comprehension is no longer easier to read than the loop that it replaces. Use a loop, or a function that has a name, for the loop that is hard to implement gracefully in a comprehension.

> Rationale: readability.

## What is reported

- A list comprehension that has more than two loop variables. The report is on the whole comprehension, from its `[` to its `]`, and it tells which variables it found.
- The variables of every `for` are added, whether they are in one pattern, `for (weight, price, discount) in zip(...)`, in one `for` with many iterations, `for i in 1:3, j in 1:3, k in 1:3`, or in many `for`, `for i in 1:3 for j in 1:3 for k in 1:3`. A `for` that has a filter, `for j in 1:3 if i < j`, counts too.
- A typed comprehension too, `Float64[... for ...]`.
- A pattern inside a pattern, `(index, (name, value))`, and a splat, `(first, rest...)`, count with each of their names. The type in `x::Int` is not a variable.
- The variables are counted by name: a name that is repeated is counted once, so `[x for x in a for x in b]` has one variable, `x`.

Not reported:

- A comprehension with two variables or fewer, however long it is and however many conditions it has. Only the number of variables is counted; the line length is limited by `line-length-limit`.
- A variable that is `_`. By convention it is the name for a value that is not wanted, as in `use-enumerate-only-if-using-element-and-index`, so it is not counted, although Julia lets a comprehension read it: `[0 for _ in 1:2, _ in 1:3, _ in 1:4]` has no variables.
- A target that is assigned to and not declared, `for (a, b[i], c) in pairs` or `for (a, b.c) in pairs`: `b[i]` and `b.c` read their names and bind none, so the first has two variables, `a` and `c`, and the second has one.
- A comprehension inside a comprehension is a comprehension of its own: its variables are not added to the ones of the comprehension around it.
- A generator that is not in brackets, `sum(w * p * d for (w, p, d) in zip(ws, ps, ds))`, and a `for` loop. They are not list comprehensions.

## Examples

**Bad style:**

```julia
weights_vec = [1.0, 2.0, 3.0]
prices_vec = [3.75, 2.95, 3.97]
discounts_vec = [0.05, 0.03, 0.02]

# Three variables from one pattern.
discount_total = sum([weight * price * discount for (weight, price, discount) in zip(weights_vec, prices_vec, discounts_vec)])

# Three variables from three iterations.
cube_vec = [i + j + k for i in 1:3, j in 1:3, k in 1:3]
```

**Good style:**

```julia
weights_vec = [1.0, 2.0, 3.0]
prices_vec = [3.75, 2.95, 3.97]
discounts_vec = [0.05, 0.03, 0.02]

# Another loop type, if the list comprehension becomes unmanageable.
discount_total = 0.0
for (weight, price, discount) in zip(weights_vec, prices_vec, discounts_vec)
    discount_total += weight * price * discount
end

# A comprehension that is concise and easy to read.
squares_vec = [i^2 for i in 1:10]
odd_number_vec = [number for number in 1:10 if isodd(number)]
sum_matrix = [i + j for i in 1:3, j in 1:3]
```
