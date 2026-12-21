# `use-dot-macro-for-complicated-broadcasts`

Use the @. macro for complicated broadcasting.

Severity: 3

## Goal

Julia supports [broadcasting](https://docs.julialang.org/en/v1/manual/arrays/#Broadcasting): a dot after a function or in front of an operator applies it to each element of an array, and Julia fuses all the dots of an expression into one loop. In a complicated expression it is hard to keep track of all the dots, and a dot that is missed does not cause an error: the expression still works, it only allocates an array for each part that has no dot. The macro `@.` writes all the dots, so none can be missed.

> Rationale: performance.

## What is reported

- A broadcast that has three dots or more, of which at least one is the dot of an operator. The report is on the whole broadcast, and on the assignment too when it is a broadcast assignment, as `@.` is written in front of it: `y .= a .* b .+ c .* d` is reported on the whole statement.
- The dots that are counted are the dots of operators (`.+`, `.*`, `.^`, `.-a`, `.!a`, `.&&`, `.||`) and of calls of functions (`sin.(a)`). Parentheses do not change the count, and a broadcast is the dots that are operands of each other: `a .* b .+ c .* d` has three.
- The dot of the assignment, in `y .= ...` and `y .+= ...`, is not counted: `y .= a .* b .+ c` has two dots and is fine.
- A broadcast in a call is reported on its own, `sum(a .* b .+ c .* d)`, as `@.` is written inside the call: `sum(@. a * b + c * d)`.

Not reported:

- A chain of calls of functions that has no operator, `sqrt.(abs.(sin.(a)))`: the dots are next to the names, and a dot that is missed is a `MethodError`, not a slower program.
- A broadcast that `@.` cannot write without changing what the code does. The macro puts a dot on every call and operator that it holds, so a call that has none, `sum(c)`, `size(e)`, `e'` or `d[length(a)]`, would be broadcast too, and so would `&&`, `||`, a chain of comparisons, a test of a type (`T <: U`), a product that is written `2x`, an assignment (`x = 1`, `x += 1`) and the call of another macro. A range, `1:n`, is not given a dot. Splice a call in with `$` if it should not be broadcast: `@. a * b + c * d + $(sum(a))`. This is a change of the code, and not one that the rule can make for you.
- A broadcast that is in the macro, `@. a * (b .+ c .+ d .+ a)`, or in `@__dot__`, which is the same macro, with or without `Base.` in front of it.
- Broadcasts that are apart: in `(a .+ b) * (c .+ d)` and `a .+ b[c .* d]` the dots are not the dots of one expression, so each is counted by itself.

The dots that are left out of an expression, as in `y = a .+ b + c .+ d`, are not reported: the expression has two dots, and the `+` in the middle makes an array that is thrown away. The macro would give `@. y = a + b + c + d`, which takes about a third of the time.

## Examples

**Bad style:**

```julia
a = [1.0, 2.0, 3.0, 4.0]
b = [-1.0, 2.0, -3.0, 4.0]
c = [1.0, 4.0, -3.0, 7.0]
d = [1.0, 4.0, -3.0, 7.0]

y = a .* b .+ c .* d .+ a .* d
y .= a .* b .+ c .* d .+ a .* d
y = sin.(a) .+ cos.(b)
total = sum(a .* b .+ c .* d)
```

**Good style:**

```julia
a = [1.0, 2.0, 3.0, 4.0]
b = [-1.0, 2.0, -3.0, 4.0]
c = [1.0, 4.0, -3.0, 7.0]
d = [1.0, 4.0, -3.0, 7.0]

y = @. a * b + c * d + a * d

# Better style if y already has the length of a, b, c and d: y is changed in place, and
# nothing is allocated. The macro is written in front of the assignment, which is `.=` then.
@. y = a * b + c * d + a * d

total = sum(@. a * b + c * d)
y .= a .* b .+ c
y = sqrt.(abs.(sin.(a)))
y = a .* b .+ c .* d .+ sum(a)
```
