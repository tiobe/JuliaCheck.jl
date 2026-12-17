# Bad: the same constant is defined twice
const ORIGIN_X = 1.0
const ORIGIN_X = 2.0  # Bad: second definition

# Bad: three definitions; each later one is reported and refers to the first definition
const TIMEOUT = 10
const TIMEOUT = 20  # Bad: second definition
const TIMEOUT = 30  # Bad: third definition

# Bad: the type does not matter, nor does the type annotation
const LIMIT = 1
const LIMIT = "one"  # Bad: another type
const LIMIT::Int = 2  # Bad: with a type annotation

# Bad: a container is defined again, as a binding, and not changed
const WEEKDAYS = ["Mon", "Tue"]
const WEEKDAYS = ["Sat", "Sun"]  # Bad: second definition

# Bad: a type alias is defined again
const Alias = Union{Int, Nothing}
const Alias = Union{Float64, Nothing}  # Bad: second definition

# Bad: a name in a list of constants is defined again, and only that name
const FIRST, SECOND = 1, 2
const SECOND = 3  # Bad: SECOND is defined above
const FIRST, THIRD = 4, 5  # Bad: FIRST is defined above, THIRD is new

# Bad: the keyword global changes nothing, in either order
const GLOBAL_A = 1
const global GLOBAL_A = 2  # Bad: second definition
global const GLOBAL_A = 3  # Bad: third definition

# Bad: redefined inside a module
module Billing

const RATE = 0.2
const RATE = 0.3  # Bad: second definition in the module

end # module Billing

# Bad: defined at the top of the file and again in a branch of an if
const CAPACITY = 10

if isdefined(Main, :EXTENDED)
    const CAPACITY = 20  # Bad: redefines the constant defined above
end

# Bad: a definition inside a macro call is still a definition
const DELIVERY = 1

@static if true
    const DELIVERY = 2  # Bad: redefines the constant defined above
end

# Bad: nested alternatives are alternatives of each other, but not of the constant above
const REGION = 1

if isdefined(Main, :EXTENDED)
    if Sys.iswindows()
        const REGION = 2  # Bad: redefines the constant defined above
    else
        const REGION = 3  # Bad: also redefines the constant defined above, and only that one
    end
end

# Bad: two definitions in the same branch; the else branch is an alternative to both
if Sys.iswindows()
    const ZONE = 1
    const ZONE = 2  # Bad: same branch as the definition above
else
    const ZONE = 3
end

# Bad: a definition after an if is not an alternative to the definitions in the if
if Sys.iswindows()
    const ITEM = 1
else
    const ITEM = 2
end

const ITEM = 3  # Bad: redefines the constant of the if, whichever branch was taken

# Bad: a loop defines the constant again at every iteration
const COUNTER = 0

for index in 1:3
    const global COUNTER = index  # Bad: defined above, and again at every iteration
end

# Bad: a loop reports a constant that has no other definition, as it is redefined too
index = 0
while index < 3
    global index += 1
    const global ATTEMPT = index  # Bad: defined again at every iteration
end

# Bad: a loop in a module
module Counting

const global STEP = 0

for index in 1:3
    const global STEP = index  # Bad: defined above, and again at every iteration
end

end # module Counting

# Good: every constant has one definition
const PRODUCT = "pen"
const CATEGORY = "stationery"

# Good: a variable that is not a constant is not a constant
changing = 1
changing = 2

# Good: the content of a constant is changed, and the constant is not defined again
const COUNTS = Ref(0)
COUNTS[] += 1
COUNTS[] = 5

const VALUES = [1, 2]
push!(VALUES, 3)
VALUES[1] = 4

# Good: the same name in different modules
module Sales

const ORDER = 1

end # module Sales

module Returns

const ORDER = 2

end # module Returns

# Good: the same name in the file and in a module is not a redefinition
const WARRANTY = 12

module Insurance

const WARRANTY = 24

end # module Insurance

# Good: the definition is chosen in an if, an elseif and an else branch
if Sys.iswindows()
    const PLATFORM = '\\'
elseif Sys.isapple()
    const PLATFORM = ':'
else
    const PLATFORM = '/'
end

# Good: the definition is chosen in ifs that are nested in the branches of another if
if Sys.iswindows()
    if Sys.WORD_SIZE == 64
        const CURRENCY = Int64
    else
        const CURRENCY = Int32
    end
elseif Sys.isapple()
    const CURRENCY = Int16
end

# Good: a loop defines constants with names that it computes, a different one each time
for name in (:ALPHA, :BETA)
    @eval const $name = 1
end

# Good: the const fields of a struct are not constants of the program
Base.@kwdef mutable struct Settings
    const retries::Int = 3
end

Base.@kwdef mutable struct Options
    const retries::Int = 5
end

# Good: a constant in quoted code does not run where it is written
function template()
    return quote
        const QUOTED = 1
        const QUOTED = 2
    end
end

# Good: the name of a constant in a loop of another module is not a definition of this one
module Neutral

const STEP = 5

end # module Neutral

# Bad: a try body and its catch body are not alternatives, as the try body may bind the name
# before it fails
try
    const global ATTEMPTED = 1
catch
    const global ATTEMPTED = 2  # Bad: redefines the constant of the try body
end
