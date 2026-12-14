# `use-american-english`

Comments should be in the American-English language.

Severity: 9

## Goal

Comments and documentation in one variety of English are consistent and easy to search. The American spelling is used, as in the Julia code base and its documentation.

## What is reported

- A comment or a docstring that contains a British spelling from the list of words of the rule, like `initialise`, `colour` or `grey`. The message names the words.
- Only whole words are matched, so `greyhound` is fine.

## Examples

**Bad style:**

```julia
# Initialise the colours of the chart.
function draw_chart()::Nothing
    return nothing
end
```

**Good style:**

```julia
# Initialize the colors of the chart.
function draw_chart()::Nothing
    return nothing
end
```
