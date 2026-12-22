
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

# RM-39311: so is a type alias with `where` clauses, and the name of a type that is known: a type
# of Base, a type that the file declares (`Holder`, below), and another alias.
const OptionalValue = Union{Float64, Nothing} where T
const Vectors = Vector{T} where T
const Scalar = Float64
const QualifiedScalar = Base.Float64
const HolderAlias = Holder
const ScalarAlias = Scalar
const Qualified = Base.Dict{String, Int}

# A parameterized type is not documented whatever the names are, as it was before RM-39311.
const FIRST_UNION, SECOND_UNION = Union{Int64, Missing}
const (FIRST_PAIR, SECOND_PAIR) = Union{Int64, Missing}

# Bad: what is not known to be a type is a constant, and has to be documented
const NOT_A_TYPE = other_name
const COMPUTED_TYPE = typeof(1)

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

# `@doc` documents a constant as a docstring above it does.
@doc "A documented constant." const DOC_CONST = 1
Base.@doc "Qualified." const QUALIFIED_DOC_CONST = 1
@doc("In parentheses.", const PARENTHESIZED_DOC_CONST = 1)
@doc "Global." global const GLOBAL_DOC_CONST = 1
@doc "Through a macro." @annotate const ANNOTATED_DOC_CONST = 1

# Bad: `@doc` without a docstring documents nothing
@doc const UNDOCUMENTED_DOC_CALL = 1
