# `function-arguments-lower-snake-case`

Function arguments must be written in "lower_snake_case".

Severity: 7

## Goal

One naming style for arguments makes code easier to read, and it matches the style of the Julia standard library: words in lower case, separated by underscores.

## What is reported

- An argument, or a keyword argument, of a function that has an uppercase letter in its name. The report is on the argument.

## Examples

**Bad style:**

```julia
function add(FirstNumber::Int, second_number::Int)::Int
    return FirstNumber + second_number
end

function scale(value; ScaleFactor=2)
    return value * ScaleFactor
end
```

**Good style:**

```julia
function add(first_number::Int, second_number::Int)::Int
    return first_number + second_number
end

function scale(value; scale_factor=2)
    return value * scale_factor
end
```
