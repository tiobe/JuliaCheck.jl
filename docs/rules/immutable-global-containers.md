# `immutable-global-containers`

Global container variables should be immutable.

Severity: 8

## Goal

A `const` fixes which object a name refers to, not what the object holds. A global array, dictionary or set can still be changed from anywhere in the program: when one part of the code changes it, every other part sees the change, which is a surprise for a developer who thinks that the code works on a copy. A tuple cannot be changed, and it is the recommended container of fixed length. An array of a fixed set of values, like the days of the week or a table of constants, is better as a tuple.

> Rationale: performance, maintenance.

## What is reported

A constant at the level of a file or a module that is given a container that can be changed, and that has elements. The constant is reported on its name, and the message says what the container is and what to use instead: a tuple for an array or a set, a `NamedTuple` or a `Base.ImmutableDict` for a dictionary.

- **An array** that is written out: `["Mon", "Tue"]`, and with the type of its elements, `Int[2, 3, 5]`, `String["a", "b"]`, `Function[sin, cos]`, `Vector{Int}[[1], [2]]`. Also with a type annotation, `const NAMES::Vector{String} = ["a"]`, and with the keyword `global`.
- **A dictionary** that is created with entries: `Dict("a" => 1)`, `Dict{String, Int}("a" => 1)`, `Dict(zip(keys, values))` and `Dict(key => value for ...)`. The same for `IdDict`, `OrderedDict` and `LittleDict`.
- **A set** that is created with elements: `Set([1, 2])` and `Set{Int}([1, 2])`. The same for `OrderedSet` and `IdSet`.
- A chained assignment, `const A = B = [1, 2]`, reports `A`, the constant: `B` is an ordinary global that holds the same array.
- The constant is reported also when the code changes it, with `push!(NAMES, "c")` or `NAMES[1] = "z"`: that is the container that can be changed, and a tuple would not allow the change.

Not reported:

- A `Ref`, as in `const PROCESSED = Ref(0)`. It is the way to hold a value that functions change: the constant is created at the module level and never bound again, and the functions only change what it holds, with `PROCESSED[] += 1`. See `do-not-create-global-variables-in-functions` and `no-global-in-functions-unless-changed`.
- A container without elements, like `Dict{String, Int}()`, `Function[]`, `[]` and `Set{Int}()`. The code fills it later, and a tuple cannot be filled, so there is nothing to suggest. A container that only gets splatted elements, `[items...]`, `Set(items...)`, `Dict(pairs...)` and `Dict(; options...)`, is not reported either: a splat can be empty, and the code does not show that there is something to fill it with. An element or an entry next to the splat, `Dict("a" => 1, pairs...)`, is.
- A matrix, `[1 2; 3 4]`, a row, `[1 2 3]`, a column, `[1; 2; 3]`, and a comprehension, `[x^2 for x in 1:5]`. A matrix is made to be used in linear algebra, and a tuple does not do that.
- A value that is created by any other function, like `zeros(3)` and `collect(1:3)`: the code does not show that it is a container with elements. A tuple, a named tuple, a `Ref`, a type, and a number, a string or a symbol, as well.
- A global that is not a constant, as in `weekdays = ["Mon"]`: `avoid-global-variables` and `prefer-const-variables-over-non-const-global-variables` report it. Once it is a constant, this rule does.
- A list of constants that gets several values, `const A, B = [1], [2]`.
- The `const` field of a struct, a constant in a function, and one in quoted code (`quote` and `@eval`).

## Examples

**Bad style:**

```julia
const WEEKDAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
const DAYS_PER_MONTH = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
const ABBREVIATIONS = Dict("Mon" => "Monday", "Tue" => "Tuesday")
const VOWELS = Set(['a', 'e', 'i', 'o', 'u'])
```

**Good style:**

```julia
const WEEKDAYS = ("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat")
const DAYS_PER_MONTH = (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
const ABBREVIATIONS = (Mon = "Monday", Tue = "Tuesday")
const VOWELS = ('a', 'e', 'i', 'o', 'u')
```

**Good style:** a value that functions change is held by a `Ref`

```julia
const PROCESSED = Ref(0)

function count_item()::Nothing
    PROCESSED[] += 1
    return nothing
end
```

## Notes

- A tuple is searched with `in` and indexed like an array, so `day in WEEKDAYS` and `WEEKDAYS[2]` keep working. A function that needs an array gets `collect(WEEKDAYS)`. A dictionary has no tuple form with the same lookup: a `NamedTuple` fits keys that are symbols, `ABBREVIATIONS.Mon`, and `Base.ImmutableDict` is a dictionary that cannot be changed.
- The StaticArrays package has fixed-length arrays too: `SVector`, `SMatrix` and `SArray` cannot be changed, and `MVector`, `MMatrix` and `MArray` can. They are placed on the stack, so they are also faster.
- The rule goes by the way the value is written, and not by its type. A name in front of brackets, `table[1]`, can be a variable that is indexed, and not the type of an array, also when it is written like a type. So only a list of the types of `Core` and `Base` is known in front of the brackets, like `Int`, `String`, `Function`, `Type`, `AbstractString` and `Vector`, and types with parameters, `Vector{Int}[...]`. A type that your program defines, as in `Point[Point(1, 2)]`, is not known, and that array is not reported. A call of a function that returns a container is not found, and neither is a container that another file gives to the constant.
- See also `avoid-resizing-arrays-and-vectors-after-initialization`, which reports the calls that change the size of an array, and `do-not-change-non-container-consts`, which reports a constant that is defined again.
