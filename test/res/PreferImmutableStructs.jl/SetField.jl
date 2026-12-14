# A call to `setfield!` may change a field of any struct: nothing in this file is reported.
mutable struct Thermostat
    target::Int
end
warm_up!(thermostat::Thermostat) = setfield!(thermostat, :target, 21)

# Not reported either: the file does not say which struct the `setfield!` call changes.
mutable struct Fan
    speed::Int
end
