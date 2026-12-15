# `avoid-non-ascii-characters`

Avoid non-ascii characters such as ∈, ∉, ≈, ≠, ≤, ≥.

Severity: 9

## Goal

Julia accepts Unicode in code, and operators like `∈` and `≠` are valid, but they are hard to use. Most keyboards cannot type them without an editor that completes them from a LaTeX name like `\in`, and a reader has to know what each one means. Some look like an ASCII character or like each other, and some are invisible, so two names can differ without showing it. Plain ASCII is typed, read, searched and diffed the same way in every tool. For the usual operators and constants there is a plain spelling: `in` for `∈`, `!=` for `≠`, `<=` for `≤`, `>=` for `≥`, `isapprox(a, b)` for `a ≈ b`, `union` for `∪`, `pi` for `π`.

## What is reported

- A non-ASCII character in code: in an identifier, like `ω` or `x₁`, in an operator, like `∈` or `≠`, and in the name of a macro, like `@∈`, or of a string macro, like `é"..."`. The name in `var"..."` is an identifier too.
- Each character is reported on its own, covering that character only, so `αβγ` is three reports.
- The message gives the code point, like `U+2208`, and the character itself when it can be seen. A character that draws nothing, like a no-break space (`U+00A0`), a combining mark or a variation selector, is called an "invisible character" in the message and is never printed in it.
- Code that is interpolated in a string, like `"$(ω)"`, and code in a `quote` block, a `:(...)` expression or an `@eval` is code, and it is checked.
- Not reported:
  - Comments, `#` and `#= ... =#`.
  - The contents of strings, in any form: with one or three quotes, docstrings, `raw"..."` and other string macros, and the contents of a character literal, like `'°'`.
  - The contents of a command string, like `` `echo café` ``. It is one token for the parser, so what is interpolated in it, like `` `echo $(ω)` ``, is not checked either.
  - A byte order mark at the very start of the file. Some editors write it, and nobody types it. Anywhere else it is a zero-width no-break space, and it is reported as an invisible character.

## Examples

**Bad style:**

```julia
function is_valid(value, allowed)
    return value ∈ allowed && value ≥ 0
end
```

**Bad style:**

```julia
ω = 2 * π * frequency
```

**Good style:**

```julia
function is_valid(value, allowed)
    return value in allowed && value >= 0
end
```

**Good style:**

```julia
omega = 2 * pi * frequency
```

**Good style:**

```julia
# The unit of the temperature is °C, as in the "Café" data set.
const UNIT = "°C"
const DEGREE = '°'

"""
Convert a temperature from °F to °C.
"""
function to_celsius(fahrenheit)
    return (fahrenheit - 32) * 5 / 9
end
```

## Notes

- The spellings that other rules accept are not always ASCII: `use-isapprox-for-comparing-floating-point-values` accepts `≈`, and this rule reports it. Write `isapprox(a, b)`, which satisfies both.
