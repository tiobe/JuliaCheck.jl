# `functions-in-boolean-expressions`

Only one boolean operator is allowed if the expression calls one or more functions.

Severity: 5

## Goal

The operators `&&` and `||` skip the rest of the expression as soon as its result is known: in `a(x) || b(x) || c(x)`, `b(x)` and `c(x)` are not called if `a(x)` is `true`, and in `a(x) && b(x) && c(x)` they are not called if `a(x)` is `false`. This is [short-circuit evaluation](https://docs.julialang.org/en/v1/manual/control-flow/#Short-Circuit-Evaluation). Which functions are called then depends on the values, which makes the code harder to reason about. With one operator it is clear what is skipped; with more, give the intermediate results a name, or use an `if`.

## What is reported

- A boolean expression that has more than one of the operators `&&` and `||`, and calls a function. The report is on the second operator.
- The operators of one expression are the ones that are operands of each other, so `(p || q) && a(x)` counts two. Parentheses do not change the count.
- The function can be anywhere in the expression, also in the first operand, which is always evaluated, and also inside an operand: `p && q && !a(x)`, `p && q && x > a(y)`, `p && q && values[a(x)]`.
- Operators are not functions: `x > 1 && y < 2 && z == 3`, `!p && !q && !r` and `x isa Int && y in values && z !== nothing` are fine as far as this rule goes. The two functions that are also operators, `isa(x, Int)` and `in(y, values)`, are not counted either; any other function is, also a cheap one like `isempty(x)` or `length(x)`. A boolean expression with more than two operators is reported by `avoid-complicated-boolean-expressions`, with or without calls.
- A boolean expression inside a call or an index is an expression of its own, so `func(p && q && r) || a(x)` is fine.
- The code that is only defined or built where the expression is, and not run, does not count: an anonymous function (`x -> a(x)`), quoted code (`:(a(x))`), and the arguments of a macro call (`@info "message" a(x)`), which a macro can use in any way.
- A boolean expression that ends in a call, like `isfile(path) && rm(path)`, is allowed with one operator, and with more it follows the same rule.

## Options

- `pure_functions`: functions that change nothing, so that it does not matter whether `&&` or `||` skips them. A call of one of them does not count, so an expression is reported only if it also calls another function, which may be in the arguments of a listed one. The list is empty by default.

```
julia -m JuliaCheck file.jl --option functions-in-boolean-expressions:pure_functions=isempty+Base.isodd
```

```toml
[options.functions-in-boolean-expressions]
pure_functions = ["isempty", "Base.isodd"]
```

A name is the whole name as the call writes it, with its module if it has one: `isodd` does not cover `Base.isodd(x)`, and `Base.isodd` does not cover `isodd(x)`. There are no wildcards. JuliaCheck does not verify that a listed function is pure. A call written as `+(a, b)` can only be listed in the configuration file, as `+` separates the names on the command line.

## Examples

**Bad style:**

```julia
res = a(x) && b(x) && c(x)
res = p && q && c(x)
res = p || q && c(x)
```

**Good style:**

```julia
res = a(x) && b(x)

res_a = a(x)
if res_a
    res_b = b(x)
end

if a(x)
    res_b = b(x)
end

isfile("cache_file.txt") && rm("cache_file")
(!isdir("cache_dir")) && mkdir("cache_dir")
res = p && q && r
```
