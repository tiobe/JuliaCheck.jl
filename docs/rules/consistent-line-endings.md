# `consistent-line-endings`

Make sure that the line endings are consistent within a file.

Severity: 7

## Goal

Files that mix line endings show up as whole-file changes in version control, and can confuse tools and editors. Use one kind of line ending in a file.

## What is reported

- A line ending that differs from the most common one in the file, among CRLF (`\r\n`), LF (`\n`) and CR (`\r`). The most common one is taken to be correct, and every line that has another one is reported.

## Examples

**Bad style:** <!-- unverified -->

```julia
# Most lines in this file end with CRLF (\r\n).
x = 1  # This line ends with CRLF.
y = 2  # This line ends with LF (\n), which is reported.
```

**Good style:** <!-- unverified -->

```julia
# Every line in this file ends with LF (\n).
x = 1
y = 2
```

## Notes

- A page in Markdown cannot show a line ending, so the examples are described and not verified.
