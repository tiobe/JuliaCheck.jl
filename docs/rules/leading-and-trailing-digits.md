# `leading-and-trailing-digits`

Floating-point numbers should always have one digit before the decimal point and at least one after.

Severity: 3

## Goal

A floating-point number written as `.5` or `1.` is easy to misread, and `1.` can look like the start of a broadcast or an operator. A digit before and after the decimal point makes the number unmistakable.

## What is reported

- A floating-point literal that starts or ends with the decimal point, like `.5` and `1.`. The message shows the number.

## Examples

**Bad style:**

```julia
half = .5
one = 1.
```

**Good style:**

```julia
half = 0.5
one = 1.0
```
