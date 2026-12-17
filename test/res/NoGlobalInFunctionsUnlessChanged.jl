module GlobalsOfTheModule

COUNTER::Int = 0
LIMIT::Int = 10
const NAMES = String[]
const TOTAL = Ref(0)
settings = Dict{String, Int}()

function read_access()::Nothing
    global LIMIT  # Bad: only reads the variable
    println("LIMIT equals ", LIMIT)
    return nothing
end

function read_only_in_a_function_with_a_change()::Nothing
    global COUNTER, LIMIT  # Bad: LIMIT is only read, COUNTER is assigned
    COUNTER = LIMIT
    return nothing
end

function change_the_content()::Nothing
    global NAMES  # Bad: push! changes what NAMES holds, not the variable
    push!(NAMES, "a")
    global settings  # Bad: an element is not the variable either
    settings["a"] = 1
    global TOTAL  # Bad: the Ref holds the value, and the variable is not assigned
    TOTAL[] += 1
    return nothing
end

function change_in_place()::Nothing
    global NAMES  # Bad: a broadcast updates the array in place
    NAMES .= "b"
    return nothing
end

function two_declarations()::Nothing
    global LIMIT  # Bad
    global LIMIT  # Bad
    return LIMIT
end

function assign_the_variable()::Nothing
    global COUNTER  # Good: assigned below
    COUNTER = 1
    return nothing
end

function change_with_an_operator()::Nothing
    global COUNTER  # Good: changed below
    COUNTER += 1
    return nothing
end

function change_in_a_nested_function()::Nothing
    global COUNTER  # Good: the function inside assigns it
    increase() = (COUNTER = COUNTER + 1)
    increase()
    return nothing
end

function change_in_a_do_block()::Nothing
    global COUNTER  # Good: the block assigns it
    foreach(1:3) do i
        COUNTER = i
    end
    return nothing
end

function change_by_destructuring()::Nothing
    global COUNTER, LIMIT  # Good: both are assigned below
    COUNTER, LIMIT = 1, 2
    return nothing
end

function change_in_a_macro_call()::Nothing
    global settings  # Good: a macro may change the variable
    @someone settings.size = 1
    return nothing
end

function assign_in_the_declaration()::Nothing
    global COUNTER = 1  # Good: the declaration assigns it
    return nothing
end

function unknown_name()::Nothing
    global NOT_IN_THE_MODULE  # Good: the rule does not know the variable
    return nothing
end

function change_in_a_template()::Nothing
    global COUNTER  # Bad: the quoted code does not run in the function
    expression = :(COUNTER = 1)
    return nothing
end

function change_with_eval()::Nothing
    global COUNTER  # Bad: @eval assigns the variable of the module without the keyword
    @eval COUNTER = 1
    return nothing
end

function change_in_an_interpolation()::Nothing
    global COUNTER  # Good: what is interpolated runs in the function
    expression = :($(COUNTER = 1))
    return nothing
end

global COUNTER  # Good: not in a function

end # module GlobalsOfTheModule
