# Bad examples
value::Float64 = Inf
strct.value = -Inf64
arrvalue[end] = Inf16

"This needs a docstring"
const my_value = Inf32

# Good examples
value::Float64 = 0.0

"Just for the tests at hand."
const AdHocType = Union{Missing, Float64}
value::AdHocType = missing

# Good examples: a keyword argument, or a parameter with a default, is not an assignment
request(url, timeout = Inf)
request(url; timeout = Inf)
request(url, retries = 3, timeout = Inf; verbose = false, limit = -Inf)
broadcast_request.(urls; timeout = Inf)
broadcast_request.(urls, timeout = Inf)
function wait_for(; maxtime = Inf) end
function wait_for(maxtime = Inf, minimum = -Inf) end
wait_for(maxtime = Inf) = nothing
wait_for(; maxtime = Inf)::Int = 1
function wait_for(; maxtime::Float64 = Inf) end
wait_for(maxtime::Real = Inf) = nothing
config = (timeout = Inf, retries = 3)
options = (; timeout = Inf)
single_option = (timeout = Inf,)

# Bad examples: an assignment that is the value of a keyword argument, or in a call
request(url, timeout = (limit = Inf))
function wait_for(; maxtime = (limit = Inf)) end
chained = (timeout = Inf)
total = (limit = Inf) + 2
request(url, (limit = Inf) + 2)
request(url, 3 * (limit = Inf))
negated = -(limit = Inf)
