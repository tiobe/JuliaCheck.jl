# Reported: a mutable struct none of whose fields is assigned anywhere in this file.
# This is the example of the rule.
mutable struct WaferSpecifications  # Bad
    diameter::Float64
    thickness::Float64
end

mutable struct Box{T} <: AbstractContainer{T}  # Bad
    contents::T
end

mutable struct Note  # Bad
    text
end

"A docstring in front of the struct."
mutable struct Sensor  # Bad
    "A docstring in front of a field."
    serial_number::Int
end

Base.@kwdef mutable struct Options  # Bad
    retries::Int = 3
    verbose = false
end

# An inner constructor that does not assign a field is not a mutation.
mutable struct Account  # Bad
    balance::Int
    Account() = new(0)
end

# Changing the contents of a field does not change the field. Assigning `capacity` changes
# the capacity of the history, not the field `history`.
mutable struct Playlist  # Bad
    tracks::Vector{Int}
    history::Vector{Int}
end
playlist = Playlist([], [])
playlist.tracks[1] = 2
playlist.tracks .= 3
playlist.tracks .+= 1
playlist.history.capacity = 4
push!(playlist.tracks, 5)

module Fleet
    mutable struct Vehicle  # Bad
        plate::String
    end
end

# Not reported: an immutable struct.
struct Coordinate
    latitude::Float64
    longitude::Float64
end

# Not reported: a mutable struct without fields is an identity token, nothing to make immutable.
mutable struct Token end
mutable struct Sentinel
    Sentinel() = new()
end

# Not reported: a field declared `const` is the accepted way to be partially immutable.
mutable struct Employee
    const id::Int
    salary::Int
end
mutable struct Product
    "A docstring in front of a const field."
    const code::String
    price::Float64
end

# Not reported: an `@atomic` field exists to be changed.
mutable struct Metrics
    @atomic hits::Int
    label::String
end

# Not reported: a field is assigned in this file, by any kind of assignment.
mutable struct Light
    brightness::Int
end
dim!(light) = light.brightness = 1

mutable struct Clock
    ticks::Int
end
function tick!(clock)
    clock.ticks += 1
end

mutable struct Cursor
    column::Int
end
function move!(cursor)
    cursor.column, row = 2, 3
    return row
end

mutable struct Thermostat
    target::Int
end
function warm_up!(thermostat)
    thermostat.target::Int = 4
end

mutable struct Door
    angle::Int
end
function open!(door)
    @inbounds door.angle = 5
end

# Only one of the fields has to be assigned.
mutable struct Login
    username::String
    attempts::Int
end
fail!(login) = login.attempts = 6

mutable struct Session
    token::String
    function Session()
        session = new()
        session.token = "anonymous"
        return session
    end
end

# Not reported, as fields are matched by name: `Publisher` has its field `name` assigned, so
# `Author`, with a field of the same name, is not reported either.
mutable struct Author
    name::String
end
mutable struct Publisher
    name::String
end
rename!(publisher::Publisher) = publisher.name = "Anonymous"

# Not reported: code in a quote or in an `@eval` is a template, not a definition.
quote
    mutable struct Template
        slot::Int
    end
end
@eval mutable struct Generated
    payload::Int
end

# A bare assignment operator in quoted code is a token without operands, not an assignment.
# The same holds for the dotted and the updating forms.
ASSIGNMENT_OPERATORS = (:(=), :(.=), :(+=), :(-=))
