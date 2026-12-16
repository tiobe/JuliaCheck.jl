# `avoid-manual-index-counters`

Do not implement your own index counter.

Severity: 3

## Goal

A variable that is set to 0 before a loop and increased by one in each iteration is the index of the element, which `enumerate` gives. The counter is one more variable to initialize, to increase in the right place and to keep in sync with the loop, and the reader has to check that it is what it seems to be. `for (index, element) in enumerate(elements)` says it in the loop and has nothing to keep up.

> Rationale: readability, maintainability and defensive programming.

## What is reported

The statement that increases the counter, `index += 1`, `index = index + 1` or `index = 1 + index`, in a `for` loop over a collection, when all of these hold, so that `enumerate` gives exactly the same index:

- The counter is set to 0 or to 1 by a statement before the loop, in the same block, with no other use of the counter between them: `index = 0`.
- The increase is a statement of the body of the loop, so it is done in every iteration: not inside an `if`, `try` or another loop, and no `continue` of the loop before it can skip it. A `continue` of a loop inside the body does not count: it ends an iteration of that inner loop only. It is the only assignment to the counter in the loop.
- The counter starts at 0 and is only used after the increase, or it starts at 1 and is only used before it: in both, it has the number of the iteration, as `enumerate` has.
- The body reads the counter, and reads the variable of the loop.
- The counter is not used after the loop, where `enumerate` leaves nothing to replace its last value.

Not reported:

- A counter that counts something else, as the elements that pass a test: its increase is inside an `if`, or after a `continue`, and `enumerate` does not give its value.
- A counter of another step (`index += 2`), a counter that counts down, and a broadcast (`index .+= 1`).
- A counter that starts at another value, or that is a parameter of the function, or that is not set just before the loop. A counter that has the index minus one, or plus one, is not the index that `enumerate` gives.
- A loop over a range, `eachindex`, `axes`, `keys`, `pairs` or `enumerate`, which have the indices already. A `while` loop, a loop with more than one iteration, and a loop that is the argument of a macro, like `@inbounds for`.
- A counter that is never read in the body, or only has the name of a keyword argument, a field or a symbol.
- A counter whose name is used after the loop in the block, also when it is another variable of the same name: this rule does not resolve names, and stays silent when in doubt. The counter set again after the loop, `index = 0`, does not count as a use.

## Examples

**Bad style:**

```julia
numbers_vec = ["one", "two", "three"]
index = 0
for number in numbers_vec
    index += 1
    println("$index $number")
end
```

**Good style:**

```julia
numbers_vec = ["one", "two", "three"]

for (index, number) in enumerate(numbers_vec)
    println("$index $number")
end

map(enumerate(numbers_vec)) do (index, number)
    println("$index $number")
end

# A counter that counts the elements that pass a test is not an index.
selected = 0
for number in numbers_vec
    if number != "two"
        selected += 1
    end
end
println(selected)
```
