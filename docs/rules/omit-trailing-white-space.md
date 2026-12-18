# `omit-trailing-white-space`

Omit white space at the end of a line.

Severity: 7

## Goal

White space at the end of a line is invisible, but they show up as changes in version control and in diffs, and many editors remove them, which makes unrelated changes in a commit.

## What is reported

- One or more spaces at the end of a line.
- Tabs, and the other characters that are white space but do not end a line, such as the no-break space, at the end of a line. A run of them, mixed with spaces, is one report.
- White space at the end of the last line of a file, if it has no line terminator.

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

- A page in Markdown cannot show white space at the end of a line, so in the bad example `␣` stands for a space, and the example is not verified.
- The range of a report is the white space alone, without the line terminator. White space inside comments and strings is reported too.
