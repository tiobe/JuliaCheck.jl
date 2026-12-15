# `omit-trailing-white-space`

Omit spaces at the end of a line.

Severity: 7

## Goal

Spaces at the end of a line are invisible, but they show up as changes in version control and in diffs, and many editors remove them, which makes unrelated changes in a commit.

## What is reported

- One or more spaces at the end of a line.

## Examples

**Bad style:** <!-- unverified -->

```julia
const MAX_ITEMS = 10␣␣
const MIN_ITEMS = 1␣
```

**Good style:**

```julia
const MAX_ITEMS = 10
const MIN_ITEMS = 1
```

## Notes

- A page in Markdown cannot show spaces at the end of a line, so in the bad example `␣` stands for a space, and the example is not verified.
