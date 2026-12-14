# `do-not-redefine-structs`

Do not redefine structs.

Severity: 3

## Goal

Since Julia 1.12, a struct can be defined again in the same module, and the new definition replaces the old one. That is useful in the REPL, but it makes code that is under maintenance hard to reason about: a call to the constructor looks the same for both definitions, so it is not clear which fields the struct has, or which definition an instance was made with. Define each struct once.

## What is reported

- A `struct` or `mutable struct` whose name is already the name of a struct that was defined earlier in the same module, or earlier in the file outside any module. The name of the later definition is reported, with the line of the earlier one.
- The type parameters and the supertype are not part of the name: `struct Account{T}` and `struct Account <: AbstractAccount` define the same struct. Neither is the difference between a `struct` and a `mutable struct`.
- Every later definition is reported, also when there are more than two.
- Structs with the same name in different modules are not reported.
- Structs in different branches of an `if`, `elseif` or `else` are not reported: they are alternatives, and only one of them is defined.
- A struct in quoted code, and a struct with an interpolated name such as `struct $name`, is not reported.

## Examples

**Bad style:**

```julia
struct Customer
    name::String
end

struct Customer
    identifier::Int
end
```

**Good style:**

```julia
struct Customer
    name::String
    identifier::Int
end
```

**Good style:**

```julia
if Sys.iswindows()
    struct Platform
        path_separator::Char
    end
else
    struct Platform
        path_separator::String
    end
end
```

## Notes

- The rule checks one file at a time, so a struct that is defined again in another file is not found.
- The rule expects code that the Julia compiler accepts. A `struct` inside a function body is a syntax error in Julia (`"struct" expression not at top level`), so it is not a case the rule handles: two structs with the same name in different functions are reported as a redefinition, with a message that does not describe the real problem.
