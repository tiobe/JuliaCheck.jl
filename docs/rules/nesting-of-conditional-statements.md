# `nesting-of-conditional-statements`

Avoid deep nesting of conditional statements.

Severity: 4

## Goal

Deeply nested `if`, `for`, `while` and `try` statements are hard to follow, because a reader has to keep every condition in mind. Return early, split the code into functions, or combine conditions to keep the nesting shallow.

## What is reported

- A conditional statement (`if`, `for`, `while` or `try`) that is nested more than three levels deep. The report is on the keyword of the statement that is too deep.
- The nesting is counted inside a function, a module, a `do` block, a `let` block or a macro, and starts again in each of them.

## Examples

**Bad style:**

```julia
function process(items::Vector{Int})::Nothing
    if !isempty(items)
        for item in items
            while item > 0
                if iseven(item)
                    println(item)
                end
                item -= 1
            end
        end
    end
    return nothing
end
```

**Good style:**

```julia
function print_even_numbers(item::Int)::Nothing
    while item > 0
        if iseven(item)
            println(item)
        end
        item -= 1
    end
    return nothing
end

function process(items::Vector{Int})::Nothing
    for item in items
        print_even_numbers(item)
    end
    return nothing
end
```
