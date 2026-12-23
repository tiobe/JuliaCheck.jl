# `avoid-extraneous-whitespace-between-open-and-close-characters`

Avoid extraneous whitespace inside parentheses, square brackets or braces.

Severity: 7

## Goal

Whitespace just inside brackets, or more than one space between the elements, makes code look uneven and noisy. A single style, with no space inside the delimiters and one space between elements, keeps code easy to scan.

## What is reported

- Whitespace after an opening `(`, `[` or `{`, and before a closing `)`, `]` or `}`.
- Whitespace around the `=` of a keyword argument, as in `f(rows = 2)` and `f(a; rows = 2)`, of the default value of a parameter, as in `function f(rows = 2)`, and of a field of a named tuple, as in `(rows = 2, cols = 3)`.
- More than one space between the elements of a call, a tuple, an array and similar constructs.
- Other whitespace next to a `,` or `;` is left to `single-space-after-commas-and-semicolons`, and that around an operator, like the `=>` of a dictionary, to `space-around-binary-infix-operators`.
- Whitespace followed by a comment, and whitespace that contains a line break, are not reported.
- An assignment is not a keyword argument, and its `=` keeps the spaces: `x = 10`, the assignment between parentheses in `f((rows = 2))`, and an assignment in the arguments of a macro call, `@m(rows = 2)`.

## Examples

**Bad style:**

```julia
spam( ham[ 1 ], [ eggs ] )
y = [  1, 3,  5 ]
f(; x = 10)
f(x, y = 10)
function g(x, y = 10) end
point = (x = 1, y = 2)
```

**Good style:**

```julia
spam(ham[1], [eggs])
y = [1, 3, 5]
f(; x=10)
f(x, y=10)
function g(x, y=10) end
point = (x=1, y=2)
x = 10
```
