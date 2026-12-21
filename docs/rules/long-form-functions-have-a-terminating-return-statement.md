# `long-form-functions-have-a-terminating-return-statement`

Long form functions should end with an explicit return statement.

Severity: 3

## Goal

An explicit `return` at the end of a function shows what the function gives back, and that this is on purpose. Without it the result is whatever the last expression happens to be, which changes silently when the code changes.

## What is reported

- A function in the long form (`function ... end`) whose last statement is not a `return`. When the last statement is an `if`, each of its branches must end with a `return`. The report is on the `end` of the function.
- An `if` or `elseif` without an `else` as the last statement: when no condition holds, the function ends without a `return`. Put a `return` after the `if`, or add an `else` branch that returns. An `if` without an `else` that is followed by a `return` is fine, as the last statement is then the `return`.
- Functions in the short form (`f(x) = ...`) and constructors inside a struct are not looked at.

## Examples

**Bad style:**

```julia
function show_name(name::String)::Nothing
    println(name)
end

function sign(number::Int)::Int
    if number < 0
        return -1
    else
        println("not negative")
    end
end
```

```julia
function sign_of(number::Int)::Int
    if number < 0
        return -1
    elseif number > 0
        return 1
    end
end
```

**Good style:**

```julia
function show_name(name::String)::Nothing
    println(name)
    return nothing
end

function sign(number::Int)::Int
    if number < 0
        return -1
    else
        return 1
    end
end

double(number::Int)::Int = 2 * number
```

```julia
function sign_of(number::Int)::Int
    if number < 0
        return -1
    elseif number > 0
        return 1
    end
    return 0
end
```
