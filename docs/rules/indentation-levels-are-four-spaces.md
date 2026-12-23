# `indentation-levels-are-four-spaces`

Indentation should be a multiple of four spaces.

Severity: 7

## Goal

One indentation width makes the structure of code visible at a glance, and avoids differences between editors. Four spaces is the width used in Julia's own code.

## What is reported

- A line that starts a statement, or with `end`, `else`, `elseif`, `catch` or `finally`, and is indented with a number of spaces that is not a multiple of four. A tab counts as four spaces.
- Only spaces and tabs are indentation. The indentation ends at any other character, like a no-break space, which `avoid-non-ascii-characters` reports.
- A line that continues a statement is not checked, so that it can be lined up with the line before: the arguments of a function, the items of an array, the second line of a condition and so on. A comment is checked when it is between the statements of a block.
- Only the width is checked, not whether the depth is right for the code on the line.
- The report covers the indentation of the line.
- A line with nothing but white space is not reported: it has no indentation, and its white space is trailing white space.
- White space at the end of the previous line is not part of the indentation.
- The first line of a file is checked like the others. A byte order mark at the very start of the file is not part of its indentation.

## Examples

**Bad style:**

```julia
function greet(name::String)::Nothing
  println("Hello, ", name)
  return nothing
end
```

**Good style:**

```julia
function greet(name::String)::Nothing
    println("Hello, ", name)
    return nothing
end
```

Continuation lines can be indented as needed:

```julia
function search(s::AbstractString,
                t::AbstractVector{UInt8},
                i::Integer)
end
```

## Notes

- Tabs are reported by `use-spaces-instead-of-tabs`.
