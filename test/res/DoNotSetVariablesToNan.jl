# Bad examples
value::Float64 = NaN
strct.value = NaN16
arrvalue[end] = 3 * Inf - Inf   # TODO this is not detected as NaN

"This needs a docstring"
const my_value = NaN32

# Good examples
value::Float64 = 0.0

"Just for the tests at hand."
const AdHocType = Union{Missing, Float64}
value::AdHocType = missing

# Good examples: a keyword argument, or a parameter with a default, is not an assignment
request(url, timeout = NaN)
request(url; timeout = NaN)
request(url, retries = 3, timeout = NaN; verbose = false, limit = -NaN)
broadcast_request.(urls; timeout = NaN)
broadcast_request.(urls, timeout = NaN)
function wait_for(; maxtime = NaN) end
function wait_for(maxtime = NaN, minimum = -NaN) end
wait_for(maxtime = NaN) = nothing
wait_for(; maxtime = NaN)::Int = 1
function wait_for(; maxtime::Float64 = NaN) end
wait_for(maxtime::Real = NaN) = nothing
config = (timeout = NaN, retries = 3)
options = (; timeout = NaN)
single_option = (timeout = NaN,)

# Bad examples: an assignment that is the value of a keyword argument, or in a call
request(url, timeout = (limit = NaN))
function wait_for(; maxtime = (limit = NaN)) end
chained = (timeout = NaN)
total = (limit = NaN) + 2
request(url, (limit = NaN) + 2)
request(url, 3 * (limit = NaN))
negated = -(limit = NaN)
