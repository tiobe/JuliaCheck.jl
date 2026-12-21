module UseDotMacroForComplicatedBroadcasts

# The examples of the rule.

a = [1.0, 2.0, 3.0, 4.0]
b = [-1.0, 2.0, -3.0, 4.0]
c = [1.0, 4.0, -3.0, 7.0]
d = [1.0, 4.0, -3.0, 7.0]
y = zeros(4)

# Five dots are hard to follow, and a missed dot makes the code slow.
y = a .* b .+ c .* d .+ a .* d  # Bad
y = @. a * b + c * d + a * d  # Good

# Updating `y` in place saves the memory that a new array takes.
y .= a .* b .+ c .* d .+ a .* d  # Bad
@. y = a * b + c * d + a * d  # Good

# The macro has a second name, `@__dot__`.
@__dot__ y = a * b + c * d + a * d  # Good

# Three dots are enough, and the dot of the assignment is not one of them.
y .= a .* b .+ c  # Good
y .= a .* b .+ c .* d  # Bad
y = a .+ b .+ c  # Good
y = a .+ b .+ c .+ d  # Bad

# Functions with a dot count, if there is an operator too.
y = sin.(a) .+ cos.(b)  # Bad
y = @. sin(a) + cos(b)  # Good

# A chain of functions has no operator, and the dots are next to the names.
y = sqrt.(abs.(sin.(a)))  # Good

# A broadcast can be in a call, and the macro is written in the call.
total = sum(a .* b .+ c .* d)  # Bad
total = sum(@. a * b + c * d)  # Good

# A range does not get a dot from the macro.
y[1:3] .= a[1:3] .* b[2:4] .+ c[1:3] .* d[2:4]  # Bad

# `@.` would put a dot on `sum` and on `length`: it cannot write the dots of these.
y = a .* b .+ c .* d .+ sum(a)  # Good
y = a .* b .+ c .* d .+ d[length(a)]  # Good
y = a .* b .+ c .* d .+ (a' * b)  # Good
y = a .* b .+ c .* d .+ 2a  # Good
y = a .* b .+ c .* d .* (Int <: Number)  # Good

# What is in the macro is not looked at, also the dots that are written there.
y = @. a * (b .+ c .+ d .+ a)  # Good

# Each of two broadcasts that are apart is its own, with its own dots.
y = (a .+ b) * (c .+ d)  # Good
y = a .+ b[c .* d]  # Good

# The broadcast is reported once, and not for the part of it.
y = ((a .* b) .+ (c .* d)) .+ (a .* d)  # Bad

function scale!(y, a, b, c, d)
    y .= a .* b .+ c .* d .+ a .* d  # Bad
    @. y = a * b + c * d + a * d  # Good
    return y
end

end # module UseDotMacroForComplicatedBroadcasts
