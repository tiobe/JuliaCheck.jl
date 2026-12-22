# `limit-nesting-of-open-and-close-characters`

Limit the number of paired characters like (), [], "" and {}.

Severity: 5

## Goal

Code with many brackets, quotation marks and parentheses nested in each other is hard to read, and so it is hard to maintain and to debug. There is typically no variable to print to see what a part of the expression gives. From four pairs on, it is hard to see which opening character belongs to which closing one. Limit the nesting to three pairs per expression, and give an intermediate result a name.

> Rationale: readability, development time.

## What is reported

- An expression in which more than three pairs are nested in each other. The pairs are `()`, `[]`, `{}` and the quotation marks of a string, `"..."` and `"""..."""`. The report is on the first character that opens a pair that is too deep, and the message tells how deep the expression goes.
- One report for each expression, however many pairs are too deep in it. Fix the report, and look again: there may be more than one place to untangle.
- Every kind of pair counts: parentheses around a call, a tuple or a plain parenthesized value, `(a + b) * c`, square brackets of an index or an array, braces of a type, `Dict{String, Vector{Tuple{Int, Int}}}` and the quotation marks of a string. The parentheses of an interpolation, `"Total: $(sum(values))"`, count as well, and so do the quotation marks around them, so that example is four pairs deep: `println(`, the quotes, `$(` and `sum(`.
- The nesting in a signature, `function parse(table::Dict{String, Vector{Tuple{Int, Int}}})`, counts like any other.
- A body that is inside brackets starts counting again: the statements of the function in `run(handler -> begin ... end)` are expressions of their own, and the nesting of the line around them is counted without them.

Not reported:

- Pairs that follow each other and are not nested, like `table[1][2][3][4]` or `make(1)(2)(3)(4)`, and a call with many arguments.
- What is inside a string, a comment, a character literal, a command string and a string macro such as `raw"(((("`. It is text, not code. The quotation marks of the string themselves are a pair.

## Options

- `max_nesting` (default 3): the most pairs that may be nested in each other. Set it from the command line with `--option limit-nesting-of-open-and-close-characters:max_nesting=4`, which keeps all the rules, or with `--enable limit-nesting-of-open-and-close-characters:max_nesting=4`, which checks only this rule. It must be 1 or more. The message gives the limit that is in use. It can also be set in a [configuration file](../../README.md#configuration-file), in the table `[options.limit-nesting-of-open-and-close-characters]`.

## Examples

**Bad style:**

```julia
println(join(sort([abs(rand(Int64)) % 10 for i::Int64 in range(1, 5)]), ", "))

println("Total: $(sum(values))")

total = ((((1 + 2) * 3) + 4) * 5)
```

**Good style:**

```julia
values = map(rand(Int, 5)) do n
    abs(n) % 10
end

sort!(values)
join(values, ", ") |> println

total = sum(values)
println("Total: $total")

total = (((1 + 2) * 3) + 4) * 5
```
