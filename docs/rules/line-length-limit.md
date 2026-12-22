# `line-length-limit`

A line of Julia code contains 92 characters or less.

Severity: 9

## Goal

Long lines are hard to read, and they do not fit next to another file, in a code review or on a small screen. A limit on the length of a line keeps code easy to read in any tool.

## What is reported

- A line with more than 92 characters, in code, comments, docstrings and strings alike. There are no exceptions, not even for a URL.
- Characters are counted, not bytes, and the line terminator is not counted.
- The report covers the part of the line that goes over the limit.

## Options

- `max_line_length` (default 92): the number of characters that a line may have. Set it from the command line with `--option line-length-limit:max_line_length=100`, which keeps all the rules, or with `--enable line-length-limit:max_line_length=100`, which checks only this rule. It must be 1 or more. The message and the synopsis give the limit that is in use. It can also be set in a [configuration file](../../README.md#configuration-file), in the table `[options.line-length-limit]`.
- **Another rule uses this option too:** [`short-hand-function-too-complicated`](short-hand-function-too-complicated.md) takes its limit from `max_line_length`, also when `line-length-limit` does not run.

## Examples

**Bad style:**

```julia
const MESSAGE = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
```

**Good style:**

```julia
const MESSAGE = "a short message" *
    " that is split over two lines"
```
