function BadFunName(x::T) where T<:Any return x end
function Get_Bacon()::Bacon return nothing end
function Get_bacon()::Bacon return nothing end
function GetBacon()::Bacon return nothing end
function Getbacon()::Bacon return nothing end
function get_Bacon()::Bacon return nothing end
function getBacon()::Bacon return nothing end
function get_SPAM_from_somewhere()::SPAM return nothing end
RetrieveBacon() = nothing
retrieve_Bacon() = nothing

# Good
function get_bacon()::Bacon return nothing end
retrieve_bacon() = nothing

# RM-37316: do not trigger on extension of a function defined in another module.
StructTypes.StructType(::Type{Measurement}) = StructTypes.Struct()
function Base.String(s::SomeString)
    return s
end
A.B.C(arg) = "bar" # Extensions in nested module

# Methods of operators are not reported, and must not abort the analysis of the file.
# The tokens `&`, `:` and `$` are not identifiers, unlike the one of `+`.
function (&)(x::Bool, y::Bool)
    return x
end
(&)(x::Missing, y::Bool) = x
function (:)(a::Int, b::Int)
    return a
end
(:)(a::Float64, b::Float64) = a
function ($)(a::Int, b::Int)
    return a
end
function Base.:(&)(x::Foo, y::Foo)
    return x
end
function Base.:(:)(a::Foo, b::Foo)
    return a
end
function (+)(a::Foo, b::Foo)
    return a
end
(|)(a::Foo, b::Foo) = a
Base.:(==)(a::Foo, b::Foo) = true
# An operator method does not hide the violations that come after it.
RetrieveSpam() = nothing
