# `do-not-type-annotate-values`

Do not type annotate values.

Severity: 2

## Goal

In a function signature, `f(port = 5432::Int)` does not restrict the type of `port`. The `::Int` is on the default value: Julia checks that `5432` is an `Int`, which it always is, and `port` can still be given any other value. The annotation was almost certainly meant for the parameter, as in `f(port::Int = 5432)`, which also lets multiple dispatch tell methods apart.

## What is reported

- The default value of a parameter that has a type annotation, when the parameter itself has none. The annotated default value is reported, and the message gives the parameter and the type to write instead.
- Positional and keyword parameters, in long-form and short-form functions, in macros, in methods with a `where` clause or a return type, in methods of a callable object, in inner constructors and in anonymous functions, `(x; k = 1::Int) -> x` and `function (x; k = 1::Int) ... end`, also with a `where` clause or a return type.
- A parameter with both annotations, `f(port::Int = default_port()::Int)`, is not reported: the annotation on the value is then a deliberate assertion.
- Keyword arguments in a call, and type assertions in a statement such as `price = prices[product]::Float64`, are not reported. They check the type of a value, and are common and useful.

## Examples

**Bad style:**

```julia
function connect(host, port = 5432::Int)
    return (host, port)
end
```

**Good style:**

```julia
function connect(host, port::Int = 5432)
    return (host, port)
end
```

## Notes

- The same mistake in the field of a struct, `retries = 3::Int` in a `@kwdef` struct, is not reported.
