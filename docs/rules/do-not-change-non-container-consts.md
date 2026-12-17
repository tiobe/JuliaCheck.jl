# `do-not-change-non-container-consts`

Do not change non-container constants.

Severity: 3

## Goal

A `const` is a promise that its value is the same wherever it is used. Since Julia 1.12, a constant can be defined again in the same module, and the new value replaces the old one (older versions of Julia gave a warning or an error). Julia allows it, but a reader can no longer rely on the constant: the value depends on which definition ran last, and a function that was compiled earlier may still use the old value. Define each constant once.

A constant that has to change should hold a container, as in `const COUNT = Ref(0)`: the constant stays bound to the same object, and `COUNT[] += 1` changes only what that object holds.

> Rationale: maintainability.

## What is reported

- A `const` whose name is already the name of a constant that was defined earlier in the same module, or earlier in the file outside any module. The name of the later definition is reported, with the line of the first one.
- The value does not matter: the rule reports the constant that is bound again, whatever it holds. A different type, a type annotation, a type alias, a number, an array: all of them are reported.
- All the forms of a definition count: `const A = 1`, `const A::Int = 1`, `const global A = 1`, `global const A = 1`, and each name in `const A, B = 1, 2`. In a list, only the name that is defined again is reported.
- Every later definition is reported, also when there are more than two.
- A constant that a `for` or `while` loop defines, as in `const global LIMIT = i`, is defined again at every iteration. It is reported with a message about the loop, even when the loop has no other definition of the name; if an earlier definition exists, the name gets a second report for it. Julia allows `const` in a loop at the top level only with the keyword `global`.
- Constants with the same name in different modules are not reported.
- Constants in different branches of an `if`, `elseif` or `else` are not reported: they are alternatives, and only one of them is defined.
- A `try` body and its `catch` body are not alternatives, so a constant in both is reported: the `try` body may bind the name before it fails, and then the `catch` body defines it again. Julia accepts `const` there only with the keyword `global`.

Not reported:

- A change of what a constant holds, `COUNT[] += 1`, `VALUES[1] = 4` and `push!(VALUES, 3)`. The constant is the same object afterwards.
- An assignment to a constant without `const`, as in `LIMIT = 2` after `const LIMIT = 1`. Julia does not accept it, as it is an error: `invalid assignment to constant`.
- A `const` field of a struct, as in `const retries::Int = 3` in a `@kwdef mutable struct`: it is not a constant of the program.
- A constant in quoted code (`quote` and `@eval`), or one with a name that is computed, as in `@eval const $name = 1` in a loop over names: each one defines another constant.

## Examples

**Bad style:**

```julia
module MyModule
    struct Point
        x::Float64
        y::Float64
    end

    const ORIGIN = Point(1.0, 1.0)
    println(ORIGIN)

    const ORIGIN = Point(2.0, 1.0)  # Redefinition, bad idea
    println(ORIGIN)
end # module MyModule
```

**Bad style:** a loop that defines the constant again at every iteration

```julia
const LIMIT = 0

for index in 1:3
    const global LIMIT = index
end
```

**Good style:**

```julia
module MyModule
    struct Point
        x::Float64
        y::Float64
    end

    const ORIGIN = Point(1.0, 1.0)  # In the end, there can be only one.
end # module MyModule
```

**Good style:** a value that has to change is held by a constant container

```julia
const LIMIT = Ref(0)

for index in 1:3
    LIMIT[] = index
end
```

## Notes

- The rule checks one file at a time, so a constant that is defined again in another file, like a file that the module includes, is not found.
- A constant that is defined with `@eval`, `Core.eval` or `setglobal!` is not covered.
- A `const Ref` is the way to have a global that functions can change. Its content is what changes, so none of the global rules reports it. A `const` array, dictionary or set with elements is reported by `immutable-global-containers` instead. See `do-not-create-global-variables-in-functions` and `no-global-in-functions-unless-changed`.
- See also `do-not-redefine-structs`, the same rule for structs, and `document-constants`.
