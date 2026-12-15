# `prefer-immutable-structs`

Immutable structs are preferred over mutable structs.

Severity: 6

## Goal

A `mutable struct` is usually allocated on the heap, and its fields can change at any place that holds a reference to it, so it is harder to reason about than a plain `struct`. A struct that does not need to be mutable should be a plain `struct`.

The rule cannot tell in general what a struct needs, and reporting every `mutable struct` would flag most of them. So it reports a `mutable struct` only when nothing in the file needs it to be mutable: none of its fields is ever assigned.

## What is reported

- A `mutable struct` with at least one field, none of whose fields is assigned anywhere in the same file. The report is on the name of the struct.
- Not reported:
  - a struct with a `const` field, which is the way to be partially immutable, or with an `@atomic` field (also written `Base.@atomic`), which exists to be changed;
  - a struct without fields, like `mutable struct Token end`: it is an identity token or a sentinel;
  - a struct with a field that is assigned in the same file, by `point.x = value`, `point.x += value`, `point.x::T = value`, `point.:x = value`, `point.var"x" = value` (the same field as `point.x`; `var"..."` writes a name that is not an identifier), a tuple such as `point.x, total = 1, 2` (also with a splat, as in `total, point.rest... = values`), or as the variable of a loop, as in `for point.x in 1:3` (also in a comprehension), also inside a macro call such as `@inbounds`. Only one of the fields has to be assigned;
  - any struct in a file that calls `setfield!` or `setproperty!`, also as `Base.setfield!`, or one of their variants `modifyfield!`, `swapfield!`, `replacefield!`, `setfieldonce!`, `modifyproperty!`, `swapproperty!`, `replaceproperty!` and `setpropertyonce!`, because there is no telling which struct is changed. These do not need an `@atomic` field;
  - any struct in a file that calls `finalizer` or `pointer_from_objref`, because both fail on an immutable struct (`finalizer(close, handle)` is the usual way to release a resource) and the call does not say which struct it is used on;
  - a struct in quoted code (`quote`, `@eval`, `Base.@eval` or `Core.@eval`): it is a template, not a definition;
  - a struct with an interpolated name, as in `@generate mutable struct $Name ... end`: the name is only known when the template is expanded.
- A change to the contents of a field is not a change to the field. `point.coordinates[i] = value`, `point.coordinates .= value` and `point.origin.x = value` do not count as assignments to `coordinates` or `origin`, so a struct whose fields are only changed like that is reported.
- An inner constructor that calls `new(...)` is not a mutation. One that assigns a field of the new object, as in `session.token = "anonymous"`, is.

## Examples

**Bad style:**

```julia
mutable struct WaferSpecifications
    diameter::Float64
    thickness::Float64
end

mutable struct Playlist
    tracks::Vector{Int}
end
playlist = Playlist([])
playlist.tracks[1] = 2
```

**Good style:**

```julia
struct WaferSpecifications
    diameter::Float64
    thickness::Float64
end
```

**Good style:**

```julia
mutable struct Thermostat
    target::Int
end

warm_up!(thermostat) = thermostat.target = 4
```

**Good style:**

```julia
mutable struct Employee
    const id::Int
    salary::Int
end
```

## Notes

- The rule looks at one file at a time. A struct whose fields are only changed from another file is reported.
- Fields are matched by name, because there is no type information: `anything.x = value` counts for every struct in the file that has a field `x`. This leans towards not reporting. For example, `publisher.name = "Anonymous"` also exempts a struct `Author` that has a field `name`.
- A struct can need to be mutable for reasons that the rule does not see, and then it is reported although it should stay as it is. Check before changing a reported struct:
  - it is passed as a `Ref{T}` to a `ccall` that writes into it;
  - the code relies on its identity, with `===`, `objectid`, an `IdDict` or a `WeakKeyDict`;
  - it is finalized or turned into a pointer in another file.
- See also `do-not-redefine-structs` and `struct-members-are-in-lower-snake-case`.
