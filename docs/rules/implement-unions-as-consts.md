# `implement-unions-as-consts`

Implement Unions as const.

Severity: 3

## Goal

A union that has a name is a variable that holds a type. If the variable is not a `const`, it can be given another value at any time, so the compiler cannot know which type it stands for, and the code that uses it is slower. A `const` is a type alias that costs nothing, and it gives the union one definition that is easy to find and to change.

> Rationale: performance and readability.

## What is reported

- A variable of a module, or of a file, that holds a `Union{...}` and is not a `const`: `MyUnion = Union{Float64, Nothing}`. It is reported on the union, once for each assignment, and the message names the variable.
- The union can have `where` clauses, `Optional = Union{T, Nothing} where T`, and the variable a type annotation, `MyUnion::Type = Union{Int, Nothing}`, or the keyword `global`, `global MyUnion = Union{Int, Nothing}`. An assignment in an `if`, an `else` or a `begin` of the module counts as well.

Not reported:

- A union that does not have a name: `value::Union{Nothing, Int}` in a field, in an argument, or as the type that a function returns, and `x isa Union{Nothing, Int}`. It is a type in a declaration, and not a variable that holds one. The rule used to report it, and that was a false positive.
- A `const`, also written `global const` and `const global`, and the value of a `const` with `where` clauses, `const Optional = Union{T, Nothing} where T`.
- A name with parameters, `Optional{T} = Union{T, Nothing}`: Julia makes it a constant without the keyword.
- A variable in a function, a `let`, a loop, a `try`, an anonymous function, a comprehension or a macro call: it is not a variable of the module, or it is not known to be one, and a `const` is a syntax error on a variable of a function.
- A variable that holds another type, `Alias = Vector{Int}`: `variables-containing-types-must-be-const` reports that.

## Examples

**Bad style:**

```julia
MyUnion = Union{Float64, Nothing}

struct Measurement
    value::MyUnion
end
```

**Good style:**

```julia
const MyUnion = Union{Float64, Nothing}

struct Measurement
    value::MyUnion
end

# A union without a name is fine.
function read_value(measurement::Measurement)::Union{Nothing, Int}
    return nothing
end
```

## Notes

- `variables-containing-types-must-be-const` is the general rule: it reports every variable that holds a type, a union or any other. A union that is held by a variable is reported by both rules, with the same fix: write `const`. This rule stays for the unions, and for the code that already selects it by its id.
- The name of such an alias should be in upper camel case, like `MaybeInt`. The rule `unions-upper-camel-case` checks it.
