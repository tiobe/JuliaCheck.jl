# `implement-unions-as-consts`

Implement Unions as const.

Severity: 3

## Goal

A `Union` type that is repeated in several places has to be changed in all of them, and its meaning is not obvious. Giving the union a name with a `const` documents the intent and keeps one definition.

## What is reported

- A `Union{...}` anywhere except as the value of a `const` declaration, for example in a field, a function argument or a return type.
- The value of a `const` can have `where` clauses, `const Optional = Union{T, Nothing} where T`, and the keyword `global` before or after `const`: it is a named union all the same, and it is not reported.

## Examples

**Bad style:**

```julia
struct Measurement
    value::Union{Nothing, Int}
end

function read_value(measurement::Measurement)::Union{Nothing, Int}
    return measurement.value
end
```

**Good style:**

```julia
const MaybeInt = Union{Nothing, Int}

struct Measurement
    value::MaybeInt
end

function read_value(measurement::Measurement)::MaybeInt
    return measurement.value
end
```

## Notes

- The name of such an alias should be in upper camel case, like `MaybeInt`. The rule `unions-upper-camel-case` checks it.
