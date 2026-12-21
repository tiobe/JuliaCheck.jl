module variables_containing_types_must_be_const

struct Point
    x::Int
    y::Int
end

# Bad: the variable holds a type
MyUnion = Union{Float64, Nothing}  # Bad: a union
BadAlias = Vector{Int64}  # Bad: a parameterized type
Index = Int  # Bad: the name of a type of Julia
QualifiedIndex = Base.Int64  # Bad: qualified with the module
PointAlias = Point  # Bad: a type that the file declares
Optional = Union{T, Nothing} where T  # Bad: with a where clause
Nothing_ = Union{}  # Bad: the empty union
Annotated::DataType = Int  # Bad: the annotation does not make it const
global GlobalAlias = Float64  # Bad: global in the module

# Bad: the variable is in the module, the `if` and the `begin` do not change that
if Sys.WORD_SIZE == 32
    WordType = Int32  # Bad: in an if
else
    WordType = Int64  # Bad: in the else
end

begin
    BlockAlias = Dict{String, Int}  # Bad: in a begin block
end

# Good: a const
const GoodUnion = Union{Float64, Nothing}
const GoodAlias = Vector{Int64}
const GoodIndex::DataType = Int
global const GlobalConstAlias = Float64
const global OtherGlobalConstAlias = Float64
const GoodOptional = Union{T, Nothing} where T

# Good: the name has parameters, and then it is a const without the keyword
ParameterizedUnion{T} = Union{T, Nothing}
ParameterizedAlias{T, N} = Array{T, N}
ParameterizedAnnotated{T}::Type = Vector{T}

# Good: a variable of a function, or of a block that is not of the module
function local_types(values::Vector{Int})::Vector{DataType}
    LocalAlias = Vector{Int}
    LocalUnion = Union{Int, Nothing}
    global created_alias = Int
    return [LocalAlias, LocalUnion, created_alias]
end

let LetAlias = Int
    LetAlias
end

for index in 1:3
    LoopAlias = Float64
end

try
    TryAlias = Int
catch
    TryAlias = Float64
end

local_lambda = () -> (LambdaAlias = Int)
squares = [(ComprehensionAlias = Int; index) for index in 1:3]

# Good: not known to be a variable of the module, or not known to hold a type
@some_macro MacroAlias = Int
A, B = Int, Float64
C = D = Int
Unknown = other_name
Computed = typeof(1)
Element = eltype(values)
SomeFunction = sin
SomeModule = Base
number = 1
holder.field = Int
holder[1] = Int

# Good: a union that is not the value of a variable
struct Measurement
    value::Union{Nothing, Int}
end

read_value(measurement::Measurement)::Union{Nothing, Int} = measurement.value
check(value::Union{Nothing, Int}) = value isa Union{Nothing, Int}

end  # module variables_containing_types_must_be_const
