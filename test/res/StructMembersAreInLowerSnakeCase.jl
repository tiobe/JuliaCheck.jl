struct Point{T}
    x::T
    y::T
end
struct Point{T} <: Pointy{T}
    x::T
    y::T
end
mutable struct MeasurementContextBad
    Dir
    NominalPosition::Point
    IntrafieldPosition::Point

    MeasurementContextBad()=new("foo", nothing, nothing)
end
struct MeasurementContextGood <: AbstractMeasurementContext
    direction::Direction
    nominal_position::Point
    intrafield_position::Point
end

# The name is found whatever comes before or after it: a docstring, `const`, `@atomic`
# or a default value.
mutable struct EmployeeBad
    "The badge number."
    BadgeNumber::Int
    const EmployeeName::String
    "The date of hire."
    const HireDate::Int
    @atomic VisitCount::Int
end
Base.@kwdef struct OptionsBad
    RetryLimit::Int = 3
end
mutable struct EmployeeGood
    "The badge number."
    badge_number::Int
    const employee_name::String
    "The date of hire."
    const hire_date::Int
    @atomic visit_count::Int
end
Base.@kwdef struct OptionsGood
    retry_limit::Int = 3
end

# `var"..."` writes a name that is not an identifier. It is the name inside that is checked.
mutable struct OddNamesBad
    var"OddName"::Int
    @atomic var"AtomicOdd"::Int
end
mutable struct OddNamesGood
    var"odd_name"::Int
    @atomic var"atomic_odd"::Int
end
