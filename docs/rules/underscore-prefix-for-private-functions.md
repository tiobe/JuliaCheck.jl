# `underscore-prefix-for-private-functions`

Private functions are prefixed with one underscore _ character.

Severity: 8

## Goal

A module has a public interface, the names that it exports or declares `public`, and the rest is private. A leading underscore in the name of a function tells a reader which side it is on at every call and definition, without a look at the `export` and `public` lines.

## What is reported

- A function in a module that is exported or declared `public` and has a name that starts with an underscore.
- A function in a module that is neither exported nor declared `public` and has a name that does not start with an underscore.
- Methods for functions of other modules are not reported, whether the name is qualified, like `Base.show` and `Base.:(==)`, or imported in the file with `import Base: show` or `import Base.show`. Only functions in a module are looked at, so a file without a module is not checked.
- A method of an operator, like `==(a, b)`, is not reported.
- An outer constructor is not reported, because it has the name of its type: a method whose name is a type of the file or a type of Julia like `String`, and a method with parameters, like `UnitRange{T}(r)`.
- A method of a callable object, like `(::Shape)(x)` or `(shape::Shape)(x)`, is not reported: it has no name that could start with an underscore.
- An anonymous function in the long form, like `function (shape, x) ... end`, is not reported: it has no name that could start with an underscore.

## Examples

**Bad style:**

```julia
module Shapes

export area

function area(side::Float64)::Float64
    return perimeter(side) / 4 * side
end

function perimeter(side::Float64)::Float64
    return 4 * side
end

end # module Shapes
```

**Good style:**

```julia
module Shapes

export area

function area(side::Float64)::Float64
    return _perimeter(side) / 4 * side
end

function _perimeter(side::Float64)::Float64
    return 4 * side
end

end # module Shapes
```
