# `pointer_from_objref` fails on a plain struct, as it needs the identity of a mutable object.
# The call does not say which struct it is used on, so nothing in this file is reported.
mutable struct Node
    value::Int
end

mutable struct Cache
    entries::Vector{Int}
end

address_of(object) = Base.pointer_from_objref(object)
address_of(Node(1))
