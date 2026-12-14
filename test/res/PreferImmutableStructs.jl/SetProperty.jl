# The same holds for a qualified call to `setproperty!`.
mutable struct Lamp
    color::String
end
repaint!(lamp::Lamp) = Base.setproperty!(lamp, :color, "red")
