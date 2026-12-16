# `variables-have-fixed-types`

Types of variables should not change.

Severity: 3

## Goal

A variable that holds values of different types is type unstable: the compiler cannot know its type, so the code that uses it is slow, and a reader has to track what it holds at each line. Use a new variable for a value of another type.

## What is reported

- A variable that is assigned a value of another type than the one it first had in the same function. The message gives both types.
- Only types that can be seen in the code are known: literals, some constructors and some basic functions, like `string`.
- A keyword argument of a call, like `request(url, timeout = 0.5)`, is not a variable: it can have another type in another call, and it is not reported.

## Examples

**Bad style:**

```julia
function describe(count::Int)::String
    text = 1
    text = string(count)
    return text
end
```

**Good style:**

```julia
function describe(count::Int)::String
    text = string(count)
    return text
end
```
