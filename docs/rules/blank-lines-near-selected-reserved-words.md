# `blank-lines-near-selected-reserved-words`

Insert one empty line around a multiline block

Severity: 7

## Goal

A multiline block, like a function, a `for` loop or an `if` statement, is a unit of its own. When it touches the code before or after it, the eye does not see where one unit ends and the next one starts. One empty line around a block separates the units without wasting space, and the same separation in every file makes code easy to scan.

## What is reported

A multiline block is a construct that ends with `end` and that spans more than one line: `function`, `macro`, `struct`, `module`, `for`, `while`, `if`, `try`, `let`, `do` and `begin`. The rule looks at each pair of consecutive statements in a file or in the body of a block, and reports the second statement of the pair, on its first line, when:

- Both statements are multiline blocks and there is no empty line between them. The message asks for an empty line before the block, as in `end` followed by `for i in 1:3`.
- One statement is a multiline definition (`function`, `macro`, `struct` or `module`) and the other is any statement, and there is no empty line between them. The message asks for an empty line before the definition, or after it, depending on the order.
- There are two or more consecutive empty lines between the statements, and one of them is a multiline block. The message asks for a single empty line. Extra empty lines between two plain statements are not reported. Empty lines that a comment separates are not consecutive, so they are not reported either: see below.

A few details about what counts:

- A docstring, a macro and the call of a `do` block belong to the block they are applied to. So `@inline function f() ... end`, a documented function, and `foreach(items) do item ... end` are blocks, and the empty line goes above the docstring or the macro.
- A comment is not an empty line, so a comment that follows a block without an empty line before it is reported. A comment above a block belongs to that block: the empty line goes above the comment.
- Because a comment is not an empty line, it breaks a run of empty lines. Only consecutive empty lines are too many, so an empty line, a comment and another empty line between two statements are not reported, even though the gap has two empty lines.
- A line that has only whitespace is an empty line.

Not reported:

- The first and the last statement of a body, since they have no neighbour on one side.
- A control flow block (`for`, `while`, `if`, `try`, `let`, `do`, `begin`) next to a statement that is not a multiline block, as in `total = 0` followed by `for i in 1:3`. Control flow often works on the statement above it, so it may be tight to it.
- A construct that is on a single line, like `struct Empty end` or `if x println(x) end`, and a function in the short form, like `double(x) = 2x`, even if it takes more than one line.
- Statements on the same line, like `a = 1; b = 2`.

## Examples

**Bad style:**

```julia
module Sensors

struct Sensor
    name::String
end
function read_sensor(sensor::Sensor)::Float64
    return 1.0
end
limit = 3
function check_limit()::Bool
    return limit > 1
end

end # module Sensors
```

**Bad style:**

```julia
function summarize(readings::Vector{Float64})::Float64
    total = 0.0
    for reading in readings
        total += reading
    end
    if total > 100
        total = 100.0
    end
    return total
end


function print_all(readings::Vector{Float64})::Nothing
    println(readings)
    return nothing
end
```

**Good style:**

```julia
module Sensors

struct Sensor
    name::String
end

function read_sensor(sensor::Sensor)::Float64
    return 1.0
end

limit = 3

"Whether the limit is reached."
function check_limit()::Bool
    return limit > 1
end

function summarize(readings::Vector{Float64})::Float64
    total = 0.0
    for reading in readings
        total += reading
    end

    if total > 100
        total = 100.0
    end
    return total
end

end # module Sensors
```
