# `use-spaces-instead-of-tabs`

Use spaces instead of tabs for indentation.

Severity: 7

## Goal

A tab is shown with a different width in different editors and tools, so tabbed code does not line up for everybody. Spaces look the same everywhere.

## What is reported

- A line that has a tab in its indentation. The report is on the first such tab, so there is one report for each line.

## Examples

**Bad style:** <!-- unverified -->

```julia
function double(value::Int)::Int
→return 2 * value
end
```

**Good style:**

```julia
function double(value::Int)::Int
    return 2 * value
end
```

## Notes

- A page in Markdown cannot show a tab, so in the bad example `→` stands for a tab, and the example is not verified.
- See also `indentation-levels-are-four-spaces`.
