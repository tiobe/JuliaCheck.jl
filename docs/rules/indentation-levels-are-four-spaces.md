# `indentation-levels-are-four-spaces`

Indentation should be a multiple of four spaces.

Severity: 7

## Goal

One indentation width makes the structure of code visible at a glance, and avoids differences between editors. Four spaces is the width used in Julia's own code.

## What is reported

- A line that is indented with a number of spaces that is not a multiple of four. A tab counts as four spaces.
- A line that continues a statement is not reported when it is lined up with what it continues: with the first item after the innermost open bracket, or the first one after a `;` in it; a closing bracket with its opening one; or with the start of an expression that began on an earlier line, like the `a` of `return a ||`.
- `end`, `else`, `elseif`, `catch` and `finally` can be at the column of the keyword that opened their block, like the `if` below. The lines inside the block are checked like any other.

  ```julia
  compile = if interactive
      1
            elseif script
      2
            end
  ```
- Names can be lined up with the first name of an `export`, `public`, `using` or `import` list.
- Of the lines that follow each other with the same wrong indentation, only the first one is reported. Blank lines do not end such a block.
- Only the width is checked, not whether the depth is right for the code on the line.
- The report covers the indentation of the line.
- A line with nothing but white space is not reported: it has no indentation, and its white space is trailing white space.
- White space at the end of the previous line is not part of the indentation.
- The first line of a file is checked like the others. A byte order mark at the very start of the file is not part of its indentation.

## Options

- `align_with_any_item` (default `true`): a continuation line can also be lined up with any item on the line of its innermost bracket, and not only with the first one:

  ```julia
  @enum(Proxy, PROXY_NONE,
               PROXY_AUTO)
  ```

  Turn it off with `--option indentation-levels-are-four-spaces:align_with_any_item=false`, or in a [configuration file](../../README.md#configuration-file), in the table `[options.indentation-levels-are-four-spaces]`.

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

Continuation lines can be lined up:

```julia
function search(s::AbstractString,
                t::AbstractVector{UInt8},
                i::Integer)
    return isempty(s) ||
           i > lastindex(s)
end
```

## Notes

- Tabs are reported by `use-spaces-instead-of-tabs`.
