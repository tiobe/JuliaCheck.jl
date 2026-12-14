# `do-not-nest-multiline-comments`

Don't nest multiline comments.

Severity: 9

## Goal

Julia allows a multiline comment `#= ... =#` to contain another one, but the nesting makes it hard to see where a comment ends, and tools and editors do not all handle it. Keep multiline comments flat.

## What is reported

- A `#=` that starts inside a multiline comment. The report is on the nested `#=`.

## Examples

**Bad style:**

```julia
#= The outer comment
#= A nested comment =#
=#
```

**Good style:**

```julia
#= A comment that
spans several lines =#
```
