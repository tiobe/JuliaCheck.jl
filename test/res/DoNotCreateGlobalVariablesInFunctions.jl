module Settings

# Globals of the module: the functions below may change them.
current_path = ""
loaded_count::Int = 0
const LIMIT = 10
global declared_early

# Bad: the function creates a global variable that the module does not have
function load_path()
    global loaded_path = "settings.toml"
    return nothing
end

# Bad: with a type annotation, and several variables of one statement
function load_pair()
    global PAIR_FIRST::Int64 = 1
    global pair_second, pair_third = 2, 3
    return nothing
end

# Bad: an anonymous function, a short form and a do block create globals too
make_global = () -> (global from_lambda = 1)
make_short() = (global from_short_form = 1)
foreach([1, 2]) do item
    global from_do_block = item
end

# Bad: the same new name in two functions is reported in each
function first_creator()
    global SHARED_NAME = 1
    return nothing
end

function second_creator()
    global SHARED_NAME = 2
    return nothing
end

# Bad: only the name that the module does not have is reported
function mixed()
    global current_path, brand_new = "other.toml", 1
    return nothing
end

# Good: the function changes globals that the module has
function change()
    global current_path = "changed.toml"
    global loaded_count += 1
    global LIMIT_CHANGED_BELOW
    global declared_early = 2
    return nothing
end

# Good: no value is given, a field or an element changes, or the global is a constant
function other_forms()
    global only_declared
    global current_path.field = 1
    global elements[1] = 2
    global const MADE_CONSTANT = 1
    return nothing
end

# Good: not in a function, so the global is at the level of the module
global at_module_level = 1
for index in 1:2
    global in_loop = index
end

end # module Settings
