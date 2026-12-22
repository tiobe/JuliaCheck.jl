# The subtype operator <: as an infix operator has one space on each side.
abstract type AbstractShape end

struct Circle <: AbstractShape end
struct Triangle <:AbstractShape end  # Bad
struct Square<: AbstractShape end  # Bad
struct Pentagon<:AbstractShape end  # Bad
struct Hexagon  <:  AbstractShape end  # Bad
struct Octagon <:	AbstractShape end  # Bad
abstract type Rhombus<:AbstractShape end  # Bad

struct Box{T <: Real} end
struct Tray{T<: Real} end  # Bad
struct Crate{T <:Real} end  # Bad
struct Chest{T<:Real} end  # Bad

function weigh(item::T)::Nothing where T <: Number end
function measure(item::T)::Nothing where T<: Number end  # Bad
function count_up(item::T)::Nothing where T <:Number end  # Bad
function tally(item::T)::Nothing where {T<:Number} end  # Bad

println(Int <: Number, Float64 <: AbstractFloat, String <: Number)
println(Int<: Number, Float64 <:AbstractFloat, String<:Number)  # Bad

# In a chain of <: the operators are checked as well.
bounded(x::T) where {Int <: T <: Number} = x
bounded_badly(x::T) where {Int<:T <: Number} = x  # Bad

# A line break on either side of the operator is not checked.
struct Wrapped{T <:
               Real} end
struct Continued{T
                 <: Real} end
parenthesized = (Int) <: (Number)
commented = Int <: # the upper bound
    Number

# Not the operator: a string, a comment (Int<:Number), and the operator used as a function.
println("Int<:Number")
(<:)(Int, Number)

# The unary operator is left to no-whitespace-around-type-operators, also when it is spaced.
function limit(arg::Container{<:AbstractShape})::Nothing end
function limit_first(arg::Container{ <: AbstractShape})::Nothing end  # Not reported here
function limit_second(arg::Container{ <:AbstractShape})::Nothing end  # Not reported here
function limit_third(arg::Container{<: AbstractShape})::Nothing end  # Not reported here

# A comma is always followed by a space, also before a unary <:. A line break is not checked.
function pair(arg::Dict{<:Number, <:AbstractString})::Nothing end
function wrapped(arg::Dict{<:Number,
                           <:AbstractString})::Nothing end

# A character that takes several bytes does not shift the report: columns count characters.
struct Ω  <:AbstractShape end  # Bad
struct Δ <:  AbstractShape end  # Bad
struct 世界<: AbstractShape end  # Bad
const ΩΩΩ = 1; struct Ψ  <:AbstractShape end  # Bad
struct Φ <: AbstractShape end

# Whitespace that is not a plain space is not one space either: here a no-break space (U+00A0).
struct NoBreak <: AbstractShape end
struct NoBreakBefore <: AbstractShape end  # Bad
struct NoBreakAfter <: AbstractShape end  # Bad
