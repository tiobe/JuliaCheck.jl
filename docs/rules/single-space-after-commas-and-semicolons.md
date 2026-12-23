# `single-space-after-commas-and-semicolons`

Commas and semicolons are followed, but not preceded, by a space.

Severity: 7

## Goal

A comma or semicolon that is followed by one space, and not preceded by one, is the usual typographic style. It makes lists of arguments and elements easy to read.

## What is reported

- Whitespace before a comma or a semicolon ("Unexpected whitespace").
- No space, or more than one space, after a comma or a semicolon ("Expected single whitespace").
- The semicolons of `;;` and `;;;`, as in `[1 2;;; 3 4]`, are one separator: the space after it is checked after the last one.
- No space is wanted between a comma or semicolon and the closing bracket after it, as in `(1,)`, `[1, 2,]`, `f(x;)` and `[x;;]`.
- A space in front of a `;;` that ends its line, which continues a row on the next line, as in `[1 2 ;;`, is not reported.
- Whitespace just inside a bracket, as in `f( ; a)` and `(a,  )`, is left to `avoid-extraneous-whitespace-between-open-and-close-characters`, where that rule checks the brackets.
- Commas and semicolons in strings, command literals, characters, comments and names written as `var"a,b"` are not checked, nor is whitespace that contains a line break.

## Examples

**Bad style:**

```julia
print_pair(first ,second)
print_pair("first" ;bold=true)
```

**Good style:**

```julia
print_pair(first, second)
print_pair("first"; bold=true)
```
