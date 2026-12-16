some_number::Float64 = 1 # Bad
const global some_other_number = 42 # Bad
another_number, another_number2 = 42506, 512 # Bad: two violations expected

function foo()
    global another_number = 512 # Good: already reported on declaration above
    global another_number2, fresh_number = 7.0, 8.0 # Bad: one violation expected for fresh_number
    global abc # Good: not an assignment
    local_var = 9 # Good: local variable
    return nothing
end

SOME_NUMBER::Float64 # Good
global const SOME_OTHER_NUMBER::Int = 42 # Good
const N1 = const N2 = 3.14159  # Good

function bar()
    global YET_ANOTHER_NUMBER = 7.0 # Good
    return nothing
end

some_function(:AnIdentifier;
            path="somepath", # RM-37330: prevent false positive for keyword argument
            file=exeFile)

CASES = (
    (m = 1, n = 1) => (x, y) -> x, y # RM-37330: prevent false positive for named tuples
)

# RM-37725: should not trigger on field assignments
ExternalModule.EXTERNAL_GLOBAL.timeout = 3600

# RM-37326: do not report on assignment to index `dict[]`
const dict = Dict() # Bad: `dict` should be upper case
dict["a"] = "b" # Good: `dict` is not declared here

# RM-37326, note 7: do not report on same global variable twice
some_number, another_number, yet_another_number = 3, 1, 1 # Bad: yet_another_number

# RM-37938: do not report inside macro body
macro mymacro(expr::Expr)
    some_name = "a"
end

# RM-37939: do not report inside struct definition
Base.@kwdef struct NiceStruct
    my_bool = true
end

some_number_also = 1 # Bad: put violation at end to check scopes are exited properly

# RM-39289: named unions are checked by `unions-upper-camel-case` instead
const MyUnion = Union{Int64, Missing} # Good
const Optional{T} = Union{T, Nothing} # Good: `T` is not a variable either
global const GlobalUnion = Union{Int64, Missing} # Good
const global OtherGlobalUnion = Union{Int64, Missing} # Good
const my_union = Union{Int64, Missing} # Good for this rule, it is bad for `unions-upper-camel-case`
const Optional = Union{T, Nothing} where T # Good: `where` clauses do not make it another kind of variable
const Pair = Union{T, S} where {T, S} # Good
const ChainedPair = Union{T, S} where T where S # Good
global const GlobalWhereUnion = Union{T, Nothing} where T # Good

# Other type aliases are not named unions, so this rule still reports them. That is the current
# scope, not a settled one: the UpperCamelCase names below are known false positives, to be
# exempted once the naming of type aliases is decided. Pinned so that an exemption added for
# unions does not silently grow to cover every `const` with a type on the right-hand side.
const NotAUnionAlias = Vector{Int64} # Bad: known false positive, a type alias but not a union
const NotAUnion = Vector{T} where T # Bad: known false positive, the same with a `where` clause
const not_a_union_alias = Vector{Int64} # Bad: not UpperCamelCase either, so it stays reported

# The bare `=` token in `:(=)` is not an assignment. It used to make the symbol table fail.
ASSIGNMENT_OPERATOR = :(=) # Good

# A tuple of names is not a named union, so this rule reports each of the names.
const first_union_name, second_union_name = Union{Int64, Missing} # Bad: not a named union

# A keyword argument is not a global variable, and it does not declare one: the assignment
# after the calls is the first declaration of the name, and it is reported.
make_widget(widget_label = "x", Widget_Limit = 5) # Good: keyword arguments
fetch_data(url, source_stream = IOBuffer(data)) # Good: a keyword argument
source_stream = "text" # Bad: the keyword above did not declare it
