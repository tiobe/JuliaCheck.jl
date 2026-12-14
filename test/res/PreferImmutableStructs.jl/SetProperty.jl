# The same holds for a qualified call to `setproperty!`.
mutable struct ChangedBySetproperty
    set_property::Int
end
change!(s::ChangedBySetproperty) = Base.setproperty!(s, :set_property, 1)
