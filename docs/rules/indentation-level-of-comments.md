# `indentation-level-of-comments`

Indent comments like the surrounding code.

Severity: 9

## Goal

A line that holds only a comment follows the same indentation rules as a line of code. A comment that is indented less than the code it belongs to interferes with the purpose of indentation, which is to make the structure of the code visible. A comment that is indented more wastes screen space.

## What is reported

- A line that holds nothing but a comment, which is not indented like the code that follows it. The code that follows is the first line after the comment that is not empty and does not hold only a comment.
- A comment in front of a line that starts with `end`, `else`, `elseif`, `catch`, `finally`, `)`, `]` or `}` may also be indented like the last line of code before the comment, or one level deeper than the line that starts with the closer (4 columns, see the option `body_indentation`). A comment in front of such a line can belong to the body that the line ends as well as to the line itself, and the second case makes a block that holds only a comment, or a comment after a statement of several lines, fine.
- A comment at the end of the file, with no code after it, may be at the start of the line or be indented like the last line of code.
- Every line of a comment between `#=` and `=#` is checked, except for the lines that are empty or hold only whitespace.
- The report covers the text of the line, without its indentation, and gives the width of the indentation that was found and the width that is expected.

## Examples

**Bad style:**

```julia
function foo()::Nothing
# This comment is not indented like
# code on this line would be.
    return nothing
end
```

**Bad style:**

```julia
function bar()::Nothing
        # This comment is not indented like
        # code on this line would be.
    return nothing
end
```

**Good style:**

```julia
function bar()::Nothing
    # This comment is indented just like code
    # on this line would be.
    return nothing
end
```

**Good style:**

```julia
function baz(x)
    if x
        a = 1
        # Indented like the code before the else.
    # Indented like the else.
    else
        a = 2
    end
    return a
end
```

**Good style:**

```julia
function qux(x)
    if x
        # Nothing to do.
    end
    return x
end
```

## Notes

- A comment after code on the same line is not reported, and neither is a comment between `#=` and `=#` that is followed by code on the line where it ends.
- A comment of several lines after code is written with the next lines aligned under the first one, and it is not reported:
  - A comment that starts in the same column as the comment after code on the line before it, or as a comment that continues it, goes on with that comment. A tab counts for four columns wherever it is, and not up to the next tab stop.
  - This is not so when that comment labels a closer. The code before it starts with `end`, `else`, `elseif`, `catch`, `finally`, `)`, `]` or `}`, as in `end # module Foo`, or it ends with `end`, `else`, `elseif`, `catch` or `finally` and the block starts on an earlier line, as in `x = 1; end # done`. A comment under it is checked like any other comment. After `end # module Foo` it is also in the column where a level of indentation is.
  - A bracket that ends a call or a collection, as in `foo(1) # a`, is code that goes on, and the comment under its comment goes on with it. So is a construct that is complete on its line, as in `abstract type Foo end # a` or `if a return end # b`: it has no end to label.
- The indentation of the code is what counts, whatever its width is. Only the body of a block that holds nothing but a comment is placed by a width, the option `body_indentation`. The width of the indentation is the business of `indentation-levels-are-four-spaces`, which also reports a comment whose indentation is not a multiple of four, so such a comment can be reported by both rules.
- A tab counts for four spaces. Tabs are reported by `use-spaces-instead-of-tabs`.
- Text that looks like a comment but is part of a string or a docstring is not a comment.

## Options

- `body_indentation` (default 4): the width in columns by which the body of a block is indented relative to the code that opens it. It decides where a comment goes in a block that holds nothing else, one level deeper than the closer. Set it for code that is indented by another width, from the command line with `--option indentation-level-of-comments:body_indentation=2`, which keeps all the rules, or with `--enable indentation-level-of-comments:body_indentation=2`, which checks only this rule, or as `Check(body_indentation=2)` where the check is created. It must be 1 or more. It can also be set in a [configuration file](../../README.md#configuration-file), in the table `[options.indentation-level-of-comments]`.
