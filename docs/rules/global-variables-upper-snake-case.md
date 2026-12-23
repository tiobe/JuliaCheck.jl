# `global-variables-upper-snake-case`

Casing of globals.

Severity: 3

## Goal

Writing global variables in UPPER_SNAKE_CASE makes them stand out from local variables, so that a reader sees at once that a value comes from outside the function.

## What is reported

- A global variable with a name that is not made only of uppercase letters, digits and underscores. The report is on the declaration of the variable, once, and not on the assignments that follow.
- A global that is first assigned in a function is reported there, as in `global max_items = 10`, or `global max_items` with `max_items = 10` on a later line. A name that is only declared, and never assigned, is not reported.
- Local variables, fields (`object.field = 1`) and elements (`dictionary["a"] = 1`) are not reported.
- A variable in a macro call, like `@testset`, is not a global, as the macro may wrap its code in a scope. So an argument like the `rtol=0.1` of `@test` is not reported either. The macros that are known to have no scope, like `@static`, `@inbounds` and `@time`, are the exception: a variable in them is checked.
- A keyword argument of a call, like `make(widget_label = "x")`, or of a signature, is not a variable: it is not reported, and it does not count as the declaration of a variable with the same name.
- A type alias, a constant that is a type, is not reported: a type is not a variable that holds a value, and types are written in UpperCamelCase, like the names of structs. These are aliases:
  - a parameterized type, with or without `where` clauses: `const IntVector = Vector{Int}`, `const Optional = Union{T, Nothing} where T`, and with a parameter in its name, `const Optional{T} = Union{T, Nothing}`;
  - the name of a type of Julia, like `const Index = Int`, qualified with `Base` or `Core` or not;
  - the name of a `struct`, an `abstract type` or a `primitive type` that the file declares, or of an alias that the file defines: `const Points = Point` after `struct Point ... end`.
- The name of an alias is not checked here. For a named union, like `const MyUnion = Union{Int, Missing}`, `unions-upper-camel-case` checks it, and no rule checks the name of the other aliases.
- A plain alias, a constant whose value is a name, qualified or not, is not reported either: it is another name for a type, a module, a function or a value, and the code does not say which. Examples are `const Artifacts = PkgArtifacts`, `const getproperty = getfield` and `const PackageSpec = Pkg.Types.PackageSpec`. A value like `nothing`, `missing`, `Inf` or `NaN` is not such a name, and a constant with a type annotation is not an alias.
- Anything else that the syntax does not show to be a type is a variable, and is reported: a call, as in `const T = typeof(x)`, a tuple of names, as in `const A, B = Vector{Int}, Set{Int}`, and a variable that is not a `const`, like `Alias = Vector{Int}`.
- An assignment to a field or an element, like `settings.count = 1` or `table[1] = 2`, declares no global and is not reported: it changes what is in a variable.
- A parametric type alias, like `Numbers{T} = Vector{T}`, is a constant, as Julia makes it one without `const`.

## Examples

**Bad style:**

```julia
max_items = 10
const default_name = "unknown"
```

**Good style:**

```julia
MAX_ITEMS = 10
const DEFAULT_NAME = "unknown"

const IntVector = Vector{Int}
const Optional = Union{T, Nothing} where T

function count_items()
    item_count = 0
    return item_count
end
```
