# `unions-upper-camel-case`

Unions should be implemented in UpperCamelCase.

Severity: 9

## Goal

A union that has a name is a type, and Julia code names types in UpperCamelCase, like `AbstractString` and `OrderedDict`. A name such as `MaybeInt` tells the reader at a glance that it is a type, and not a variable or a function.

## What is reported

- A named union: a `const` assignment of a `Union{...}`, with a name that does not start with a capital letter, has an underscore or a space, or has two capital letters in a row, like `MY_UNION`. The report is on the name.
- A parametric union is named by the identifier before the curly braces, so `const optional_value{T} = Union{T, Nothing}` is reported as `optional_value`.
- `global const` and `const global` declare named unions too, and so does a union with a type annotation on the name (`const my_union::Type = Union{...}`) or with `where` clauses (`const my_union = Union{T, Nothing} where T`).
- Not reported:
  - a union that is not a `const`, like `my_union = Union{Int, Missing}`: `implement-unions-as-consts` reports that one;
  - a union used inline in a signature or in a field;
  - a `const` that is not a `Union{...}`, like `const my_alias = Vector{Int}`.

## Examples

**Bad style:**

```julia
const my_union = Union{Int64, Missing}
const My_Union = Union{Int64, Missing}
const MY_UNION = Union{Int64, Missing}
const myUnion = Union{Int64, Missing}
const optional_value{T} = Union{T, Nothing}
```

**Good style:**

```julia
const MyUnion = Union{Int64, Missing}
const OptionalValue{T} = Union{T, Nothing}
```

## Notes

- The test for UpperCamelCase is the one of `type-names-upper-camel-case`. Like that rule, it reports a name with two capital letters in a row, such as `JSONValue`.
- Only a single name is checked. A tuple of names, as in `const A, B = Union{...}, Union{...}`, is not: none of the names is reported.
- `global-variables-upper-snake-case` does not report a named union, because this rule applies to it. Neither does it report the other type aliases, like `const IntVector = Vector{Int}`, as they are types as well. No rule checks their names.
- See also `implement-unions-as-consts`, `variables-containing-types-must-be-const`, `too-many-types-in-unions` and `type-names-upper-camel-case`.
