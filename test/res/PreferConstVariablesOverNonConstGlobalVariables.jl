some_number::Float64 = 1
const global some_other_number = 42

function foo()
    global yet_another_number = 7.0 # OK: 'global const' is not allowed in function scope
end

SOME_NUMBER::Float64
global const SOME_OTHER_NUMBER::Int = 42
const N1 = const N2 = 3.14159

CAPS_NUMBER::Int64 = 12

function bar()
    global YET_ANOTHER_NUMBER = 7.0 # OK: 'global const' is not allowed in function scope
    d, e, f = 1, 2, 3
    return d, e, f
end

some_function(:AnIdentifier;
            path="somepath", # RM-37336: prevent false positive for keyword argument
            file=exeFile)

const CASES = (
    (m = 1, n = 1) => (x, y) -> x, y # RM-37336: prevent false positive for named tuples
)

# RM-37722: Multi-var assignments should report on each variable
a, b, c = bar()

const g, h = 1, 2 # OK: const applies to all here: https://docs.julialang.org/en/v1/base/base/#const

p::Float16, q::Int64 = foo()

# RM-37723: Enum values are OK
@enum MyEnum::Int64 begin
    VAL1 = 128
    VAL2 = 42
    VAL3 = 0
end

# RM-37724: Do statement creates an anonymous function: so vars inside are not global
map(1:10) do x
    mult = 2
    y = mult * x
end

GLOBAL.field = "val" # Mutation, not declaration -> OK here

dict_data = Dict() # Should report here
dict_data["string1"] = "string test" # Mutation of a dict should not trigger rule
dict_data["int1"] = 31 # Mutation of a dict should not trigger rule

# A broadcast fills what the name already is, and creates no global.
filled .= 1.0
also_filled .+= 1.0
