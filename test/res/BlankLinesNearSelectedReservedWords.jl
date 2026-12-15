# Multiline blocks are separated from each other by one empty line.
module Good

struct Sensor
    name::String
end

function read_sensor(sensor::Sensor)::Float64
    return 1.0
end

"Writes the reading to the log."
function write_log(reading::Float64)::Nothing
    println(reading)
    return nothing
end

# A comment belongs to the block below it.
function reset_sensor(sensor::Sensor)::Nothing
    return nothing
end

# Control flow may be tight to the statement it works on, and the body of a block
# starts and ends without an empty line.
function summarize(readings::Vector{Float64})::Float64
    total = 0.0
    for reading in readings
        total += reading
    end

    if total > 100
        total = 100.0
    elseif total < 0
        total = 0.0
    else
        total += 1
    end
    return total
end

function print_all(readings::Vector{Float64})::Nothing
    count = 0
    foreach(readings) do reading
        println(reading)
    end
    println(count)
    try
        println(readings[1])
    catch
        println("none")
    end

    foreach(readings) do reading
        println(reading)
    end
    return nothing
end

# Single-line constructs need no empty lines.
double(x) = 2x
triple(x) = 3x
struct Empty end
struct Other end
const LIMIT = 3
if LIMIT > 1 println("high") end
for i in 1:LIMIT println(i) end
quadruple(x) =
    4x
quintuple(x) = 5x

# Statements on one line have no gap.
first_value = 1; second_value = 2
if LIMIT > 1
    println("high")
end; for i in 1:LIMIT
    println(i)
end

# Extra empty lines are only a problem around a multiline block.
third_value = 3


fourth_value = 4

# A line with only whitespace is an empty line.
function blank_with_spaces()::Nothing
    return nothing
end
    
function after_spaces()::Nothing
    return nothing
end

end # module

module Bad

function read_sensor()::Float64
    return 1.0
end
function write_log()::Nothing  # Bad
    return nothing
end

if true
    println("yes")
end
for i in 1:3  # Bad
    println(i)
end
while false  # Bad
    println("never")
end

try
    println("trying")
catch
    println("failed")
end
let sensor = 1  # Bad
    println(sensor)
end

struct Sensor
    name::String
end
sensor = Sensor("a")  # Bad

limit = 3
function check_limit()::Bool  # Bad
    return limit > 1
end

function close_sensor()::Nothing
    return nothing
end
"Opens the sensor."  # Bad
function open_sensor()::Nothing
    return nothing
end

function reset_sensor()::Nothing
    return nothing
end
# Calibrates the sensor.
function calibrate_sensor()::Nothing  # Bad
    return nothing
end

function slow_read()::Int
    return 1
end
@inline function fast_read()::Int  # Bad
    return 2
end

begin
    println("block")
end
@sync begin  # Bad
    println("synchronized")
end
module Inner  # Bad
    value = 1
end
macro twice(expr)  # Bad
    return :($expr; $expr)
end

function print_each(readings::Vector{Float64})::Nothing
    foreach(readings) do reading
        println(reading)
    end
    foreach(readings) do reading  # Bad
        println(reading)
    end
    return nothing
end

function nested()::Nothing
    function helper()::Nothing
        return nothing
    end
    function other_helper()::Nothing  # Bad
        return nothing
    end

    return nothing
end

function write_first()::Nothing
    return nothing
end


function write_second()::Nothing  # Bad
    return nothing
end

function write_third()::Nothing
    return nothing
end
    
    
# Writes the fourth reading.
function write_fourth()::Nothing  # Bad
    return nothing
end

end # module
