# Bad: an array of strings is a global that can be changed from anywhere
const WEEKDAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]  # Bad: use a tuple

# Bad: the same for an array of numbers, also when it is written on more than one line
const DAYS_PER_MONTH = [  # Bad: use a tuple
    31, 28, 31, 30, 31, 30,
    31, 31, 30, 31, 30, 31,
]

# Bad: the type of the elements, in front of the brackets, or as a type annotation
const PRIMES = Int[2, 3, 5, 7]  # Bad: use a tuple
const BYTES = UInt8[0x01, 0x02]  # Bad: use a tuple
const NAMES::Vector{String} = ["a", "b"]  # Bad: use a tuple
const PAIRS = Tuple{Int, Int}[(1, 2), (3, 4)]  # Bad: use a tuple
const ROWS = Vector{Int}[[1, 2], [3]]  # Bad: use a tuple
const HANDLERS = Function[sin, cos]  # Bad: use a tuple
const ELEMENT_TYPES = Type[Int, Float64]  # Bad: use a tuple

# Bad: elements that are computed, or an array with only some elements written out
const SQUARES = [1, 4, 9, 16 + 0]  # Bad: use a tuple
const WITH_REST = [0, DAYS_PER_MONTH...]  # Bad: use a tuple

# Bad: a dictionary with entries, with or without the types of its keys and values
const ABBREVIATIONS = Dict("Mon" => "Monday", "Tue" => "Tuesday")  # Bad: use an immutable container
const COUNTS = Dict{String, Int}("a" => 1)  # Bad: use an immutable container
const BY_NAME = Base.Dict("a" => 1)  # Bad: use an immutable container
const BUILT = Dict(zip(WEEKDAYS, 1:7))  # Bad: use an immutable container
const KEYWORD_ENTRIES = Dict(; one = 1)  # Bad: use an immutable container
const NEXT_TO_SPLAT = Dict("a" => 1, extra...)  # Bad: use an immutable container
const NEXT_TO_KEYWORD_SPLAT = Dict(; one = 1, extra...)  # Bad: use an immutable container
const SQUARES_BY_NUMBER = Dict(index => index^2 for index in 1:5)  # Bad: use an immutable container

# Bad: a set with elements
const VOWELS = Set(['a', 'e', 'i', 'o', 'u'])  # Bad: use an immutable container
const SMALL = Set{Int}([1, 2, 3])  # Bad: use an immutable container

# Bad: a chained assignment gives the constant the container of the last value
const CHAINED = chained_copy = [1, 2]  # Bad: use a tuple
const CHAINED_DICTIONARY = first_copy = second_copy = Dict("a" => 1)  # Bad: use an immutable container

# Bad: the keyword global changes nothing, in either order
const global GLOBAL_LIST = [1, 2]  # Bad: use a tuple
global const OTHER_GLOBAL_LIST = [1, 2]  # Bad: use a tuple

# Bad: in a module, and in an if or a loop at the level of a module
module Calendar

const MONTHS = ["Jan", "Feb"]  # Bad: use a tuple

if Sys.iswindows()
    const SEPARATOR = [';']  # Bad: use a tuple
end

for _ in 1:1
    const global LEAP_YEARS = [2000, 2004]  # Bad: use a tuple
end

end # module Calendar

# Bad: a constant that the file changes is still a container that can be changed
const QUEUE = [1]  # Bad: use a tuple, or hold the changing value in a Ref

function enqueue(item)
    push!(QUEUE, item)
    return nothing
end

# Good: a tuple cannot be changed
const WEEKDAYS_TUPLE = ("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat")
const DAYS_PER_MONTH_TUPLE = (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
const POINT = (1.0, 2.0)
const NAMED = (first = 1, second = 2)
const EMPTY_TUPLE = ()

# Good: a Ref is the way to hold a value that functions change, and it is not a container here
const PROCESSED = Ref(0)
const LIMIT = Ref{Int64}(10)

# Good: containers without elements are filled by the code, and a tuple cannot be filled
const CACHE = Dict{String, Int}()
const HOOKS = Function[]
const LOG = String[]
const PENDING = []
const SEEN = Set{Int}()
const SEEN_TOO = Set(Int[])
const EMPTY_DICTIONARY = Dict()
const FROM_NOTHING = Dict(;)

# Good: what the code does not show to be a container that can be changed
const TABLE_ROW = DAYS_PER_MONTH_TUPLE[1]
const ZEROS = zeros(3)
const COPY = copy(WEEKDAYS_TUPLE)
const SPLAT_ONLY = [WEEKDAYS_TUPLE...]
const FROM_KEYWORDS = Dict(; keywords...)
const FROM_PAIRS = Dict(pairs...)
const FROM_PAIRS_ARRAY = Dict([pairs...])
const FROM_ELEMENTS = Set(elements...)
const FROM_ELEMENTS_ARRAY = Set([elements...])
const MATRIX = [1 2; 3 4]
const ROW = [1 2 3]
const COLUMN = [1; 2; 3]
const COMPREHENSION = [index^2 for index in 1:5]
const ELEMENT = table[1]
const BROADCAST = (existing_list .= [1, 2])
const CHAINED_EMPTY = chained_empty_copy = Int[]
const FIRST_QUEUE = Workqueues[1]
const FIRST_POINT = Point[Point(1, 2)]
const FUNCTION_RESULT = make_table()

# Good: types are not containers
const Numbers = Vector{Int}
const IntegerOrNothing = Union{Int, Nothing}

# Good: a constant that gets several values, which are not written out one by one
const FIRST_LIST, SECOND_LIST = [1], [2]

# Good: a variable that is not a constant is reported by other rules
changing_list = [1, 2]

# Good: a struct field is not a global
mutable struct Settings
    const items::Vector{Int}
end

Base.@kwdef struct Options
    const items::Vector{Int} = [1, 2]
end

# Good: quoted code does not run where it is written
function template()
    return quote
        const QUOTED = [1, 2]
    end
end

for name in (:ALPHA, :BETA)
    @eval const $name = [1, 2]
end

# Good: a local variable is not a global
function local_list()
    items = [1, 2]
    return items
end
