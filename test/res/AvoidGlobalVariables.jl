some_number::Float64 = 1
const global some_other_number = 42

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

function change_globals()
    global some_number = 2.0  # Bad: changes a global of the module
    global SOME_NUMBER  # Bad: the function assigns it below
    SOME_NUMBER = 3.0
    return nothing
end

function create_globals()
    global NEW_IN_FUNCTION = 1  # Good: reported by do-not-create-global-variables-in-functions
    return nothing
end

function read_globals()
    global some_number  # Good: reported by no-global-in-functions-unless-changed
    return some_number
end

function increase_globals()
    global some_number += 1  # Bad: changes a global of the module
    return nothing
end

# A broadcast fills what the name already is, and creates no global.
filled .= 1.0
also_filled .+= 1.0
