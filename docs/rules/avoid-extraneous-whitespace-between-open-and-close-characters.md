# `avoid-extraneous-whitespace-between-open-and-close-characters`

Avoid extraneous whitespace inside parentheses, square brackets or braces.

Severity: 7

## Goal

Whitespace just inside brackets, or more than one space between the elements, makes code look uneven and noisy. A single style, with no space inside the delimiters and one space between elements, keeps code easy to scan.

## What is reported

- Whitespace after an opening `(`, `[` or `{`, and before a closing `)`, `]` or `}`.
- Whitespace before a `,` or `;`, and around the `=` of a keyword argument.
- More than one space between the elements of a call, a tuple, an array, a dictionary and similar constructs.
- Whitespace followed by a comment, and whitespace that contains a line break, are not reported.

## Examples

**Bad style:**

```julia
spam( ham[ 1 ], [ eggs ] )
y = [  1, 3,  5 ]
f(; x = 10)
```

**Good style:**

```julia
spam(ham[1], [eggs])
y = [1, 3, 5]
f(; x=10)
```
