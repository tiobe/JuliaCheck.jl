# `newline-at-file-end`

Single newline at the end of file.

Severity: 7

## Goal

A text file is a sequence of lines, and every line ends with a newline. Without one at the end, tools can show the last line wrong, and version control marks it as changed when more code is added after it.

## What is reported

- A file that does not end with a newline (`\n`) or a carriage return. An empty file has no lines, and is not reported.

## Examples

**Bad style:** <!-- unverified -->

```julia
module Shapes

const SIDES = 4

end # module Shapes
# This file has no newline after the last line.
```

**Good style:** <!-- unverified -->

```julia
module Shapes

const SIDES = 4

end # module Shapes
# This file ends with a newline after the last line.
```

## Notes

- A page in Markdown cannot show whether a file ends with a newline, so the examples are described and not verified.
