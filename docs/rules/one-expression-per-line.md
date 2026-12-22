# `one-expression-per-line`

The number of expressions per line is limited to one.

Severity: 7

## Goal

Several statements on one line are easy to miss, and they make a line long and hard to scan. One statement per line shows the steps of a program, and lets a debugger and version control point at a single step.

## What is reported

- A semicolon that separates statements on one line. The report is on the semicolon.
- A semicolon at the end of a line, in a keyword argument list (`f(a; b=1)`) and in an array literal (`[1; 2]`, `[1 2;;; 3 4]`) is not reported.

## Examples

**Bad style:**

```julia
x = 4; y = 5
for index in 1:3; println(index); end
```

**Good style:**

```julia
x = 4
y = 5
for index in 1:3
    println(index)
end

values = [1; 2; 3]
```
