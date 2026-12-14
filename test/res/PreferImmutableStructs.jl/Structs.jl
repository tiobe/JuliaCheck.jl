# Reported: a mutable struct none of whose fields is assigned anywhere in this file.
mutable struct Plain  # Bad
    a::Int
    b::Float64
end

# The example of the rule.
mutable struct WaferSpecifications  # Bad
    diameter::Float64
    thickness::Float64
end

mutable struct Parametric{T} <: AbstractThing{T}  # Bad
    value::T
end

mutable struct Untyped  # Bad
    untyped_field
end

"A docstring in front of the struct."
mutable struct Documented  # Bad
    "A docstring in front of a field."
    documented_field::Int
end

Base.@kwdef mutable struct KeywordDefaults  # Bad
    kw_a::Int = 1
    kw_b = 2
end

# An inner constructor that does not assign a field is not a mutation.
mutable struct WithConstructor  # Bad
    constructor_field::Int
    WithConstructor() = new(1)
end

# Changing the contents of a field does not change the field.
mutable struct ContainerHolder  # Bad
    items::Vector{Int}
    nested::Vector{Int}
end
holder = ContainerHolder([], [])
holder.items[1] = 2
holder.items .= 3
holder.items .+= 1
holder.nested.size = 4
push!(holder.items, 5)

module Inner
    mutable struct InModule  # Bad
        in_module_field::Int
    end
end

# Not reported: an immutable struct.
struct Immutable
    immutable_field::Int
end

# Not reported: a mutable struct without fields is an identity token, nothing to make immutable.
mutable struct Token end
mutable struct TokenWithConstructor
    TokenWithConstructor() = new()
end

# Not reported: a field declared `const` is the accepted way to be partially immutable.
mutable struct PartlyConst
    const fixed::Int
    free::Int
end
mutable struct DocumentedConst
    "A docstring in front of a const field."
    const documented_fixed::Int
    documented_free::Int
end
Base.@kwdef mutable struct KeywordConst
    const kw_fixed::Int = 1
    kw_free::Int = 2
end

# Not reported: an `@atomic` field exists to be changed.
mutable struct Atomic
    @atomic atomic_field::Int
    plain_next_to_atomic::Int
end

# Not reported: a field is assigned in this file, by any kind of assignment.
mutable struct AssignedPlain
    assigned_plain::Int
end
change_plain!(s) = s.assigned_plain = 1

mutable struct AssignedOperator
    assigned_operator::Int
end
function change_operator!(s)
    s.assigned_operator += 1
end

mutable struct AssignedTuple
    assigned_tuple::Int
end
function change_tuple!(s)
    s.assigned_tuple, other = 2, 3
    return other
end

mutable struct AssignedTyped
    assigned_typed::Int
end
function change_typed!(s)
    s.assigned_typed::Int = 4
end

mutable struct AssignedInMacro
    assigned_in_macro::Int
end
function change_in_macro!(s)
    @inbounds s.assigned_in_macro = 5
end

mutable struct AssignedOneOfTwo
    left_unchanged::Int
    assigned_one_of_two::Int
end
change_one!(s) = s.assigned_one_of_two = 6

mutable struct AssignedInConstructor
    assigned_in_constructor::Int
    function AssignedInConstructor()
        self = new()
        self.assigned_in_constructor = 7
        return self
    end
end

# Not reported, as the match is by name: another struct's field has the same name.
mutable struct SharedName
    shared_name::Int
end
mutable struct SharedNameOwner
    shared_name::Int
end
reset!(owner::SharedNameOwner) = owner.shared_name = 0

# Not reported: code in a quote or in an `@eval` is a template, not a definition.
quote
    mutable struct Quoted
        quoted_field::Int
    end
end
@eval mutable struct Evaluated
    evaluated_field::Int
end

# A bare assignment operator in quoted code is a token without operands, not an assignment.
# The same holds for the dotted and the updating forms.
ASSIGNMENT_OPERATORS = (:(=), :(.=), :(+=), :(-=))
