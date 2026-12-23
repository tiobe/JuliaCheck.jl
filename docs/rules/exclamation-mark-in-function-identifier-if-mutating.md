# `exclamation-mark-in-function-identifier-if-mutating`

Only functions postfixed with an exclamation mark can mutate an argument.

Severity: 4

## Goal

By convention a Julia function that changes one of its arguments has a name that ends with `!`. A reader then sees at the call site that an argument can change, and does not need to read the function to know.

## What is reported

- A function without an `!` at the end of its name that changes one of its arguments: it assigns to the argument, to one of its elements or fields, uses a broadcast assignment like `argument .= 0`, or passes the argument to a function whose name ends with `!`, like `push!` or `Base.push!`, as the argument that it changes: the first one, but the second one for `lmul!(A, B)` and `ldiv!(A, B)`, which put the result in `B`.
- The report is on the function, and the message names the argument.
- A function without a body (`function f end`) is not looked at.
- A method of a callable object, like `function (f::Foo)(x)` or `(::Foo)(x) = ...`, is not looked at either: it has no name to add an `!` to.

- A call written as `BLAS.f!(...)` or `LAPACK.f!(...)` is not looked at: these often take flags before the argument that they change.

## Examples

**Bad style:**

```julia
function reset_values(values::Vector{Int})::Nothing
    values[1] = 0
    return nothing
end

function add_item(items::Vector{Int}, item::Int)::Nothing
    push!(items, item)
    return nothing
end
```

**Good style:**

```julia
function reset_values!(values::Vector{Int})::Nothing
    values[1] = 0
    return nothing
end

function add_item!(items::Vector{Int}, item::Int)::Nothing
    push!(items, item)
    return nothing
end
```

## Notes

- See also `functions-mutate-only-zero-or-one-arguments`.
