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

# A union with `where` clauses is a named union as well, whatever the number of clauses.
const optional_where = Union{T, Nothing} where T # Bad
const OptionalWhere = Union{T, Nothing} where T # Good
const pair_where = Union{T, S} where {T, S} # Bad
const PairWhere = Union{T, S} where {T, S} # Good
const chained_where = Union{T, S} where T where S # Bad
const ChainedWhere = Union{T, S} where T where S # Good
global const global_where = Union{T, Nothing} where T # Bad
const not_a_union_where = Vector{T} where T # Good: not a union

# Known limitation: only a single name is checked. With several names assigned at once, as in
# `const A, B = Union{...}, Union{...}`, none of them is recognized as a named union.
const first_union, second_union = Union{Int64, Missing}, Union{Int64, Nothing} # Not checked

# Not a named union, so out of scope for this rule.
not_const_union = Union{Int64, Missing} # Good: `variables-containing-types-must-be-const` reports this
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

# A tuple of names is not a named union either, also when the value is a single union (it fails at
# run time, because a union cannot be iterated). Neither is a left side without a name, which Julia
# rejects. None of them is checked, and none of them may make the check fail.
const tuple_first, tuple_second = Union{Int64, Missing} # Not checked
const (paren_first, paren_second) = Union{Int64, Missing} # Not checked
const 1 = Union{Int64, Missing} # Not checked: malformed
const "text" = Union{Int64, Missing} # Not checked: malformed
const ((),) = Union{Int64, Missing} # Not checked: malformed
