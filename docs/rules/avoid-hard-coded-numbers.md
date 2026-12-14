# `avoid-hard-coded-numbers`

Avoid hard-coded numbers.

Severity: 3

## Goal

A number that appears in code without a name, a magic number, gives no hint of what it means, and it is easy to change in one place and forget in another. Give a number that is used more than once a name with a `const`.

## What is reported

- A literal number that is used again: the first use of a number is remembered, and every later use of the same number is reported with the line of the first use.
- Common numbers are never reported: `0`, `1`, `60`, `90`, `180`, `270`, `360`, the powers of 10 and the powers of 2 up to 2^20, and the floats `0.1`, `0.01`, `0.001`, `0.0001` and `0.5`.
- Numbers in a `const` declaration and in an array literal are not reported.

## Examples

**Bad style:**

```julia
area = 3.14 * radius^2
volume = 3.14 * radius^3
```

**Good style:**

```julia
const PI_APPROXIMATION = 3.14
area = PI_APPROXIMATION * radius^2
volume = PI_APPROXIMATION * radius^3
```
