# `infinite-while-loop`

Do not use while true.

Severity: 5

## Goal

A `while true` loop hides why it stops: the reason is in a `break` somewhere in the body. A condition on the loop makes the stop criterion visible, and the state that is needed to know why the loop ended can be kept in variables.

## What is reported

- A `while` loop with the condition `true`. The report is on the condition.

## Examples

**Bad style:**

```julia
while true
    line = readline()
    if isempty(line)
        break
    end
    println(line)
end
```

**Good style:**

```julia
line = readline()
while !isempty(line)
    println(line)
    line = readline()
end
```
