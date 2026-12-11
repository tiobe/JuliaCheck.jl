const my_union = Union{Int64, Missing} # Bad
const My_Union = Union{Int64, Missing} # Bad
const MY_UNION = Union{Int64, Missing} # Bad
const myUnion = Union{Int64, Missing} # Bad

const MyUnion = Union{Int64, Missing} # Good
const MyUnion2 = Union{Int64, Missing} # Good: digits are allowed

# Parametric unions are named by the identifier before the curly braces.
const optional_value{T} = Union{T, Nothing} # Bad
const OptionalValue{T} = Union{T, Nothing} # Good

# The `global` forms are named unions as well.
global const global_const_union = Union{Int64, Missing} # Bad
const global const_global_union = Union{Int64, Missing} # Bad
global const GlobalConstUnion = Union{Int64, Missing} # Good
const global ConstGlobalUnion = Union{Int64, Missing} # Good

# A type annotation on the name does not change which name is checked.
const typed_union::Type = Union{Int64, Missing} # Bad
const TypedUnion::Type = Union{Int64, Missing} # Good

# Not a named union, so out of scope for this rule.
not_const_union = Union{Int64, Missing} # Good: `implement-unions-as-consts` reports this
const not_a_union = Vector{Int64} # Good: a type alias, but not a union
const not_a_type = 42 # Good
const NOT_A_TYPE = Union # Good: `Union` without parameters is not a union declaration
const a_symbol = :(=) # Good: the operator token `=` has no children and must not break the check

# Unions without a name are not checked.
function unnamed(argument::Union{Int64, Missing})::Union{Int64, Missing}
    local_union = Union{Int64, Missing} # Good: not a constant
    return argument
end

module Inner
    const inner_union = Union{Int64, Missing} # Bad
    const InnerUnion = Union{Int64, Missing} # Good
end
