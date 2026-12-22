# `function-identifiers-in-lower-snake-case`

Function name should be written in "lower_snake_case".

Severity: 8

## Goal

One naming style for functions makes code easier to read, and it matches the style of the Julia standard library: words in lower case, separated by underscores.

## What is reported

- A function whose name has an uppercase letter. Functions in the short form, like `GetName() = 1`, are included.
- A method for a function of another module, like `Base.String(x::MyType)` or `A.B.C(x)`, or one whose name the file imports, as with `import Base: IteratorSize`, is not reported, because its name is not yours to choose.
- A constructor inside a struct is not reported, because it has the name of the type.
- An outer constructor is not reported for the same reason: a method whose name is that of a `struct`, an `abstract type`, a `primitive type` or a type alias of the file, or of a type of Julia like `String`, and a method with parameters, like `UnitRange{T}(r)`. A constructor of a type that is declared in another file is still reported when the type is not one of Julia's that the rule knows.
- A method of an operator, like `Base.:+(a::Bacon, b::Bacon)` or `(&)(a::Bacon, b::Bacon)`, is not reported, because an operator has no case.
- A method of a callable object, like `(::Bacon)(x)`, `(frying::Bacon)(x)` or `(::Type{T})(x)`, is not reported, because the method has no name: `Bacon`, `frying` and `Type` are the type and the variable of the object that is called.
- An anonymous function in the long form, like `function (Frying, x) ... end`, is not reported, because it has no name: `Frying` is its first parameter.

## Examples

**Bad style:**

```julia
function getBacon()::Nothing
    return nothing
end

RetrieveBacon() = nothing
```

**Good style:**

```julia
function get_bacon()::Nothing
    return nothing
end

retrieve_bacon() = nothing

Base.String(item::Bacon) = "bacon"
```

## Notes

- See also `type-names-upper-camel-case`.
