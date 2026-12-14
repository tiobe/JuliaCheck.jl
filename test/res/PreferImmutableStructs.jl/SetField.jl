# A call to `setfield!` may change a field of any struct: nothing in this file is reported.
# Here `update!` changes the `Thermostat` and the `Fan`, but only its callers know that:
# the struct and the field are not in its definition.
mutable struct Thermostat
    target::Int
end

mutable struct Fan
    speed::Int
end

update!(device, field::Symbol, value) = setfield!(device, field, value)
update!(Thermostat(21), :target, 18)
update!(Fan(2), :speed, 3)
