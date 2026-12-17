# Bad:
num_vector = Real[1.0, 2, 3] # Type will be Vector{Real}. Real is abstract.
another_vector = Array{Number}[]
a_set = Set{AbstractFloat}([1.0, 2, 3])
double_array = Array{Array{Number}}
triple_array = Array{Array{Array{Number}}}
const POWERS_OF_WRONG_TYPE = Set{Integer}([2^i for i in 1:20])

# Good:
num_vector = [1.0, 2, 3] # Type will be Vector{Float64}. Float64 is concrete.
num_vector = Int[1, 2, 3] # If Int is preferred
another_vector = Array{Int128}[]
a_set = Set{Float64}([1.0, 2, 3])
double_array = Array{Array{Int64}}
triple_array = Array{Array{Array{Int32}}}
const POWERS_OF_TWO = Set{Int64}([2^i for i in 1:20])

# Good: empty braces hold no type, so there is nothing to check (this used to abort the analysis).
const EMPTY_TUPLE = Tuple{}
empty_tuple = Tuple{}()
empty_ref = NTuple{}[]

# Bad: the analysis goes on after the empty braces.
after_empty = Set{Integer}()

# Bad: every type parameter is looked at, not only the first one.
mixed_dict = Dict{String, Real}()
nested_dict = Dict{String, Array{Number}}()
both_abstract = Dict{Real, Number}()
pair_list = Vector{NTuple{2, Integer}}()
maybe_numbers = Vector{Union{Real, Nothing}}()
named_list = Vector{NamedTuple{(:a,), Tuple{Integer}}}()

# Good: concrete types in every position.
string_dict = Dict{String, Int}()
matrix_array = Array{Int, 2}[]
sized_ints = NTuple{3, Int}

# Good: a Union, tuple or named tuple as a whole is a type for signatures: no elements.
const INTEGER_OR_NOTHING = Union{Integer, Nothing}
const INTEGER_OR_PAIR = Union{Integer, Tuple{Integer, Integer}}
const POINT = Tuple{Real, Real}
DimsInteger{N} = NTuple{N, Integer}
const NAMED_POINT = NamedTuple{(:x, :y), Tuple{Real, Real}}

# Good: calling a type converts a value, it does not create a container.
converted = Integer(2.0)
unsigned_count = Unsigned(3)
as_real = Real(1)
