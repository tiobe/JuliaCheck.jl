# `space-around-binary-infix-operators`

Selected binary infix operators and the = character are followed and preceded by a single space.

Severity: 7

## Goal

A space on each side of a binary operator separates the operands, and makes an expression easy to read. A uniform style avoids a mix of `a+b` and `a + b`.

## What is reported

- An infix operator, like `+`, `*`, `==`, `&&` or `.+`, and the assignment `=`, that does not have exactly one space before and after it.
- The power operator `^` must have no space around it, and neither must an operator inside an index, as in `values[index+1]`. A call of a function or an anonymous function in an index starts afresh: its operators take one space, as in `values[f(index + 1)]` and `values[map(x -> x + 1, range)]`. The brackets of a typed array, like `Float64[x + 1, y]`, are not an index. As it is written like one, this holds only for the types of `Base` and `Core` that the rule knows, a parameterized type like `Vector{Int}[...]`, and the types that the file declares.
- The range operator `:`, the dot of field access, the type operators (`::`, `<:` and `>:`), and whitespace that contains a line break are not checked. A space before a comment is allowed.
- The `=` of a keyword argument, as in `f(rows=2)`, of the default value of a parameter, as in `function f(rows=2)`, and of a field of a named tuple, as in `(rows=2, cols=3)`, is not checked: `avoid-extraneous-whitespace-between-open-and-close-characters` asks for no spaces around it. An assignment between parentheses of its own, like `f((rows = 2))`, is still an assignment.
- The `...` of `f(args...)` and `g(rest...) = 0` is not a binary operator, and is not checked.
- An operator that has no operands on both sides is not checked: one that is passed as a value or used as the name of a method, as in `reduce(&, values)` and `(&)(a, b) = a`, and the `$` of an interpolation like `$(x)`.
- The `=` of an option of a macro, like `@test x ≈ y atol=1e-8`, is not checked. This is an assignment to a plain name in a macro call that has other arguments too, and whose macro is not one that runs its code as it is, like `@inbounds` or `@time`. The `=` of a `let` binding is an assignment, and is checked.

## Examples

**Bad style:**

```julia
total=price*quantity
area = side ^ 2
next_item = values[index + 1]
```

**Good style:**

```julia
total = price * quantity
area = side^2
next_item = values[index+1]
rounded = values[round(Int, index / 2)+1]
rows = count(values, limit=10)
```
