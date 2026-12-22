# `do-not-comment-out-code`

Do not comment out code.

Severity: 9

## Goal

Commented-out code clutters a file, and it goes out of date because nobody compiles or tests it. A version control system keeps old code, so delete it. Use comments to explain, not to store code.

## What is reported

- A comment, or a block of consecutive comments, that can be parsed as Julia code and contains a keyword or one of the symbols `( ) [ ] { } = :: ->`. If the block as a whole is not code, each comment is looked at on its own.
- A comment that is a single word is not seen as code, and neither is code in a docstring.
- A comment of one line that opens with a label, a word with a colon and a space after it, like `# Note: (optional)`, is prose and is not reported, although Julia can read it as a range. A macro call after the label, like `# TODO: @test x == 1`, is still reported.

## Examples

**Bad style:**

```julia
# for item in items
#     println(item)
# end
total = 0
# total = compute_total(items)
```

**Good style:**

```julia
# Print every item, and then compute the total.
for item in items
    println(item)
end
total = compute_total(items)
```
