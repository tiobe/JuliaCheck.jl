# The same holds for a qualified call to `setproperty!`: `restyle!` does not say which struct
# or which property it changes.
mutable struct Lamp
    color::String
end

mutable struct Sign
    text::String
end

restyle!(item, property::Symbol, value) = Base.setproperty!(item, property, value)
restyle!(Lamp("white"), :color, "red")
restyle!(Sign("open"), :text, "closed")
