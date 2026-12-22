module no_whitespace_around_type_operators

module Bad
    function foo(arg :: Float64) :: Nothing
        return """nothing but
                a line break, or two.
            """
    end
    function bar(arg:: Float64):: Nothing return round(arg) end
    function kar(arg ::Float64) ::Nothing return round(arg) end
    function roo(arg ::Vector{<: Number})::Nothing return length(arg) end
    function doo(arg::Vector{ <: Number})::Nothing return length(arg) end
    Base.string(:: Type{NotOKStatus}) = "NOK"
    function loo(arg::Vector{>: Number})::Nothing return length(arg) end
    # The space after a comma is not around the operator, but one inside or after `{` is.
    function par(arg::Dict{<:Number, <: Number})::Nothing return length(arg) end
    function qar(arg::Union{ <:Number, <:Number})::Nothing return length(arg) end
end # Bad

module Good
    function foo(arg::Float64)::Nothing return round(arg) end
    function bar(arg::Vector{<:Number})::Nothing return length(arg) end
    ACM.create_model_type(::Val{Symbol("fres0comb")}) = Fresnel(0, CombinedDirection())
    Base.string(::Type{OKStatus}) = "OK"
    # The infix forms need whitespace: that is checked by whitespace-around-subtype-operator.
    struct Dog <: AbstractAnimal end
    struct Cage{T <: AbstractAnimal} end
    feed(animal::T) where T <: AbstractAnimal = animal
    println(Dog <: AbstractAnimal, AbstractAnimal >: Dog)
    # The whitespace after a comma, a line break included, is not around the operator.
    function pair(arg::Dict{<:Number, <:AbstractString})::Nothing return length(arg) end
    function over(arg::Dict{>:Number, >:AbstractString})::Nothing return length(arg) end
    function wrapped(arg::Dict{<:Number,
                               <:AbstractString})::Nothing return length(arg) end
    # The whitespace in front of a unary operator is only reported after an opening bracket.
    const Numbers = Union{
        <:Number,
        >:Int
    }
    function typed(
        ::Int,
        ::Float64
    )::Nothing end
    bound() = return <:Number
    choose(a) = a ? <:Number : <:Int
    commented = Union{ # why
        <:Number}
end # Good

end # module no_whitespace_around_type_operators
