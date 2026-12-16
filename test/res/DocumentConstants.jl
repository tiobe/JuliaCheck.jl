
# Bad
const MAGTHRESHOLD::Float64 = 3.00 # In ppm
const THEANSWER = 42

struct MyType
    x::Int
end
const UNDOCUMENTED_GLOBAL_ITEM = MyType(3)
const myvar = {}
const MyVector = Vector{Float64}(undef, 3)

# Good
"MAG_THRESHOLD is dimensionless. A value of 0 means no expansion."
const MAG_THRESHOLD::Float64 = 3e-6

"The Answer to the Ultimate Question of Life, the Universe, and Everything"
const THE_ANSWER = 42

"Cierto!"
const E_VERO = true

# RM-37765: No docstring needed for 'type aliases'
const AnyTree = Union{SyntaxNode, GreenNode}
const MyTuple = Tuple{SyntaxNode, GreenNode}

# No docstring needed for a `const` field of a struct: it is not a constant of the program.
mutable struct Holder
    const bits::Vector{UInt64}
    const count::Int
    total::Int
end

# In a `@kwdef` struct the field has a default value, which is not a constant either.
Base.@kwdef mutable struct Settings
    const limit::Int = 10
    name::String = "none"
end

# Bad: the rule still reports a constant after the structs above
const UNDOCUMENTED_AFTER_STRUCTS = 1

# A field can also be wrapped in a macro call, with or without a docstring.
Base.@kwdef mutable struct Annotated
    @annotate const limit::Int = 10
    "The name."
    @annotate const name::String = "none"
end

# Bad: a macro call around a constant that is not a field does not hide it
@annotate const UNDOCUMENTED_MACRO_CONSTANT = 1
