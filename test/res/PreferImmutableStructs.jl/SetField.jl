# A call to `setfield!` may change a field of any struct: nothing in this file is reported.
mutable struct ChangedBySetfield
    set_field::Int
end
change!(s::ChangedBySetfield) = setfield!(s, :set_field, 1)

mutable struct Bystander
    bystander_field::Int
end
