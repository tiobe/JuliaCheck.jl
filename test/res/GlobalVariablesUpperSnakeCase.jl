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

# RM-39311: the other type aliases are types as well, and not variables that hold a value. No
# rule checks their names, so they are not reported, whatever their names are.
const NotAUnionAlias = Vector{Int64} # Good: a type alias but not a union
const NotAUnion = Vector{T} where T # Good: the same with a `where` clause
const not_a_union_alias = Vector{Int64} # Good for this rule: no rule checks the name of an alias
const NestedScopes = Stack{Scope} # Good
const TypeAlias = ParameterizedType{Float32, SubString, Vector{Int32}} # Good
const Qualified = Base.Dict{String, Int} # Good: a qualified type
const Parametric{T} = Vector{T} # Good: `T` is not a variable either
const Annotated::Type = Vector{Int64} # Good
global const GlobalAlias = Vector{Int64} # Good
const global OtherGlobalAlias = Vector{Int64} # Good

# The name of a type is a type too, when it is known to be one: a type of Base, a type that the
# file declares, and an alias that the file defines. The declarations can come after the alias.
const Scalar = Float64 # Good
const QualifiedScalar = Base.Float64 # Good
const MyScope = Scope # Good: a struct of the file
const MyThing = AbstractThing # Good: an abstract type of the file
const MyOctet = Octet # Good: a primitive type of the file
const Renamed = NotAUnionAlias # Good: an alias of the file
struct Scope end
abstract type AbstractThing end
primitive type Octet 8 end

# What is not known to be a type is a variable that this rule still reports.
const unknown_name = other_name # Good: a plain alias
const qualified_name = Some.Other.Name # Good: a plain alias, by a qualified name
const computed_type = typeof(1) # Bad: a call, the syntax does not say that it is a type
const first_alias, second_alias = Vector{Int64}, Set{Int64} # Bad: a tuple of names, two violations
alias_not_const = Vector{Int64} # Bad: not a const, so a variable that holds a type

# The bare `=` token in `:(=)` is not an assignment. It used to make the symbol table fail.
ASSIGNMENT_OPERATOR = :(=) # Good

# A tuple of names is not a named union, so this rule reports each of the names.
const first_union_name, second_union_name = Union{Int64, Missing} # Bad: not a named union

# A keyword argument is not a global variable, and it does not declare one: the assignment
# after the calls is the first declaration of the name, and it is reported.
make_widget(widget_label = "x", Widget_Limit = 5) # Good: keyword arguments
fetch_data(url, source_stream = IOBuffer(data)) # Good: a keyword argument
source_stream = "text" # Bad: the keyword above did not declare it

# A broadcast fills what the name already is, and creates no global.
filled .= 1.0
also_filled .+= 1.0

function values_of_a_global()
    # Good: only the name of the global is a global, not what its value assigns.
    global COMPUTED_VALUE = begin
        inner_local = 1
        inner_local + 1
    end
    global OUTER_NAME = chained_name = 2 # Bad: chained_name
end

function declared_first()
    global assigned_later
    assigned_later = 1 # Bad: assigned_later
    assigned_later = 2 # Good: already reported
    global never_assigned # Good
    global shadowed
    let shadowed = 1
        shadowed = 2 # Good: a local of the `let`
    end
    function inside()
        local shadowed = 3
        shadowed = 4 # Good: local
    end
    inner() = (shadowed = 5) # Bad: shadowed
    return nothing
end

global declared_at_top
declared_at_top = 1 # Bad: declared_at_top

let
    global function declared_as_function(argument)
        inside_it = argument # Good: local
        return inside_it
    end
end
