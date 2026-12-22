# `do-not-change-generated-indices`

Do not change generated indices.

Severity: 5

## Goal

In a loop like `for i in 1:n`, `for key in keys(d)` or `for (i, x) in enumerate(xs)`, Julia generates the index for each iteration. Assigning to it in the body is confusing, because the next iteration continues with the generated value and not with the assigned one. Use another variable for the changed value.

## What is reported

- An assignment to the loop variable inside the body of a `for` loop that iterates over a range (`1:n`), `enumerate`, `eachindex`, `axes`, `keys` or `pairs`. For `enumerate` and `pairs` it is the index or key, the first variable, and not the element. A loop can have more than one variable, `for i in 1:n, j in 1:m`, and each one is looked at.
- A compound assignment, `i += 1`, `i -= 1`, `i *= 2` and the like, and a destructuring that has the variable, `i, j = j, i`.
- Assignments in any part of the body: in the branches of an `if` (`elseif` and `else` too) and of a `try` (`catch`, `else` and `finally`), in a nested `for`, `while`, `let` or `begin` block, and in an expression, as in `if (i = 2) > 1`, `a && (i = 2)`, `a ? (i = 2) : 0` and `@inbounds i = 2`.
- The report is on the variable that is assigned.

Not reported:

- An assignment to something else: another variable, an element, `values[i] = 1`, a part of the variable, `i.field = 1`, the keyword of a call, `f(i = 1)`, and a named tuple, `(i = 1, j = 2)`.
- A variable with the same name that is not the index: the variable of an inner loop, `for i in values` (an inner loop that makes an index is looked at for its own variable, and it is reported once), a `let i = 1`, a `catch i`, and `local i`, from where it is declared on in the block.
- Code that runs apart from the loop and has its own variables: a function, an anonymous function, a `do` block, a macro, a comprehension, quoted code and `@eval`. A closure that assigns the variable is not reported.
- A loop over something that does not make an index, `for name in names`.

## Examples

**Bad style:**

```julia
for (index, name) in enumerate(names)
    index = 1
    println(index, name)
end
```

```julia
for index in 1:length(names)
    if index == 1
        println("first")
    else
        index += 1
    end
end
```

```julia
for index in 1:3, other in 1:3
    other = 2
end
```

**Good style:**

```julia
for (index, name) in enumerate(names)
    first_index = 1
    println(first_index, index, name)
end
```

```julia
for index in 1:length(names)
    next_index = index
    if index == 1
        println("first")
    else
        next_index += 1
    end
    println(next_index)
end
```
