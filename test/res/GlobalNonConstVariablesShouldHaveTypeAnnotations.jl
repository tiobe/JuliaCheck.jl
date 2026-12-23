some_number::Float64 = 1
global some_other_number = 42

function foo()
    global yet_another_number = 7.0
    return nothing
end

SOME_NUMBER::Float64
global const SOME_OTHER_NUMBER::Int = 42
const N1 = const N2 = 3.14159

function bar()
    global YET_ANOTHER_NUMBER = 7.0
    return nothing
end

SOME_STRING = "Tell 'em this string is a string!"

module MyModule
YES_REALLY_ANOTHER_NUMBER = 2.5
AND_A_STRING = "This string is secretly.. a string!"
end # MyModule

# Each name without a type is reported, and not the whole left-hand side
first_one, second_one::Int = 1, 2
global third_one, fourth_one
holder.field, fifth_one = 1, 2

# Every name in a chain of assignments is a global
sixth_one = seventh_one::Int = eighth_one = 1
global ninth_one = tenth_one = 2

# A broadcast fills what the name already is, and creates no global.
filled .= 1.0
also_filled .+= 1.0
