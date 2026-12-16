# `use-enumerate-only-if-using-element-and-index`

Use enumerate only if the element and its index are used.

Severity: 3

## Goal

The `enumerate` function takes a collection and yields a tuple for each element, with the index of the element and the element itself. This is convenient when both are needed. If the index is not used, iterate over the collection itself; if the element is not used, iterate over the indices, with `eachindex`, or with `1:length` for a collection that has no indices, like a `Set`. An unused part of the pair makes the reader look for where it is used, and suggests that the code once needed it.

> Rationale: readability, maintainability and defensive programming.

## What is reported

- The pattern that takes the pairs of `enumerate` apart, `(index, element)`, when the index, the element or both are not used. It is reported once for each pattern, and the message tells which part is not used.
- In a `for` loop, in a comprehension or a generator, in a do-block, `map(enumerate(values)) do (index, element)`, and in an anonymous function, `map(((index, element),) -> element, enumerate(values))`. The call can have keyword arguments too, `sum(enumerate(values); init = 0) do (index, element)`.
- The function can be written `enumerate`, `Base.enumerate`, `Iterators.enumerate` or `Base.Iterators.enumerate`.
- A part that is `_` is not used. An element that is itself a pattern, `(index, (name, value))`, is used if any of its names is used.
- The rule does not know what the collection is, so it suggests both ways to iterate over the indices. For a lazy iterator that has no indices and no length, like `Iterators.filter(...)` or `eachline(io)`, neither applies, and an unused element is reported all the same.
- A name is used if it appears anywhere in the loop, the generator or the function: in the body, in the condition of a filter, in the iterations that follow, in a string with `$name`, or in a nested function. The rule reports a name only when it is certainly not used, so it also accepts a name that is only the name of a keyword argument or of a field.

Not reported:

- A pair that is not taken apart, `for pair in enumerate(values)`, as the rule cannot tell which part of `pair` is used.
- `enumerate` as one of many iterators, `zip(enumerate(values), others)`, and a function that is not the `enumerate` of Julia.
- A do-block or an anonymous function in a call that has other arguments than `enumerate(...)` and keyword arguments, like `mapreduce(+, enumerate(values)) do (index, element)`: the function that is called decides what it gives to the do-block, and it is not known that it is the pair.
- A hand-written index counter, as in `index += 1` inside a loop.

## Examples

**Bad style:**

```julia
numbers = ["one", "two", "three"]

for (index, number) in enumerate(numbers)
    println(number)
end

for (index, number) in enumerate(numbers)
    println(index)
end
```

**Good style:**

```julia
numbers = ["one", "two", "three"]

for number in numbers
    println(number)
end

for index in eachindex(numbers)
    println(index)
end

for (index, number) in enumerate(numbers)
    println("$index $number")
end

map(enumerate(numbers)) do (index, number)
    println("$index $number")
end
```
