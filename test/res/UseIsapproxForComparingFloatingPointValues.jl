module UseIsapproxForComparingFloatingPointValues

# The names of the module that stand for a float, or do not.
const REFERENCE_VALUE = 0.3
const TOLERANCE = 1e-6
const SCALE = 0.5
const MAX_COUNT = 3
ratio_limit::Float64 = 0.9

# The example of the rule.
function check(floating_point_result)
    if floating_point_result == REFERENCE_VALUE  # Bad
        println("Check passed")
    end
    if isapprox(floating_point_result, REFERENCE_VALUE)  # Good
        println("Check passed")
    end
end

function float_literals(x, y)
    res = x == 0.1  # Bad
    res = x != 0.1  # Bad
    res = x ≠ 0.1  # Bad
    res = 0.1 == x  # Bad
    res = x == 1e-3  # Bad
    res = x == 1.0f0  # Bad
    res = x == -0.5  # Bad
    res = x == 0x1p-2  # Bad
    res = x == 0.0  # Bad
    res = 0.1 == 0.2  # Bad
    res = x == y  # Good
    res = x == 1  # Good
    res = x != 0  # Good
    res = x == "0.1"  # Good
    res = x == 'a'  # Good
    res = x == nothing  # Good
end

# Only the equality is a problem, and isapprox is the answer.
function other_operators(x)
    res = x === 0.1  # Good
    res = x !== 0.1  # Good
    res = x < 0.1  # Good
    res = x <= 0.1  # Good
    res = x > 0.1  # Good
    res = x >= 0.1  # Good
    res = isapprox(x, 0.1)  # Good
    res = x ≈ 0.1  # Good
    res = !isapprox(x, 0.1)  # Good
    res = x != 0.1 || x == 0.2  # Bad x2
end

# The comparison with these has a rule of its own.
function special_values(x)
    res = x == NaN  # Good
    res = x != NaN  # Good
    res = x == Inf  # Good
    res = x == -Inf  # Good
    res = x == Base.Inf32  # Good
    res = x == NaN32  # Good
    res = x == 0.1 || x == Inf  # Bad
    res = x == missing  # Good
end

function conversions_and_functions(x, text)
    res = x == Float64(text)  # Bad
    res = x == Float32(text)  # Bad
    res = x == float(text)  # Bad
    res = x == sqrt(text)  # Bad
    res = x == Base.sqrt(text)  # Bad
    res = x == exp(text)  # Bad
    res = x == sin(text)  # Bad
    res = x == log10(text)  # Bad
    res = x == hypot(text, 2)  # Bad
    res = x == parse(Float64, text)  # Bad
    res = x == convert(Float32, text)  # Bad
    res = x == zero(Float64)  # Bad
    res = x == rand()  # Bad
    res = x == randn()  # Bad
    res = x == eps(Float64)  # Bad
    res = x == pi  # Bad
    res = x == π  # Bad
    res = x == Float64  # Good
    res = x == Int(text)  # Good
    res = x == round(Int, text)  # Good
    res = x == parse(Int, text)  # Good
    res = x == convert(Int, text)  # Good
    res = x == zero(Int)  # Good
    res = x == rand(1:6)  # Good
    res = x == length(text)  # Good
    res = x == abs(text)  # Good
    res = x == (text::Float64)  # Bad
    res = x == (text::Int)  # Good
end

function arithmetic(x, y)
    res = x + 0.1 == y  # Bad
    res = x == y - 0.1  # Bad
    res = x * 0.5 == y  # Bad
    res = x ^ 0.5 == y  # Bad
    res = 2.0 ^ x == y  # Bad
    res = (x + 0.1) * 2 == y  # Bad
    res = -(0.5 * x) == y  # Bad
    res = -0.5 * x == y  # Bad
    res = x .+ 0.1 == y  # Bad
    res = x / 2 == y  # Bad
    res = x / y == 1  # Bad
    res = x + 1 == y  # Good
    res = x * 2 == y  # Good
    res = x ^ 2 == y  # Good
    res = x ÷ 2 == y  # Good
    res = x % 2 == 0  # Good
    res = -x == y  # Good
    res = x // 2 == y  # Good
    res = x + y == 3  # Good
end

function typed_parameters(a::Float64, b::Int, c, d::Float32 = 1, e = 0.5; tol = 1e-6, count = 1)
    res = a == b  # Bad
    res = b == c  # Good
    res = c == d  # Bad
    res = c == e  # Bad
    res = c == tol  # Bad
    res = b == count  # Good
    res = b != c  # Good
    res = a ≠ c  # Bad
end

function typed_parameter_types(a::AbstractFloat, b::BigFloat, c::Float16, d::Base.Float64, e::Real, f::Union{Float64, Nothing}, g::Vector{Float64}, h::Number)
    res = a == 1  # Bad
    res = b == 1  # Bad
    res = c == 1  # Bad
    res = d == 1  # Bad
    res = e == 1  # Good
    res = f == 1  # Good
    res = g == 1  # Good
    res = h == 1  # Good
end

function local_variables(n)
    total = 0.0
    count = 0
    ratio = n / 2
    scaled = ratio * 3
    inverted = 1 - scaled
    res = total == n  # Bad
    res = count == n  # Good
    res = ratio == n  # Bad
    res = scaled == n  # Bad
    res = inverted == n  # Bad
    res = n == total  # Bad
    res = total == count  # Bad
    res = count == count  # Good
end

function annotated_variables(n)
    typed::Float64 = 1
    local declared::Float32
    local other_declared::Int
    narrow::Int = 1.0
    res = typed == n  # Bad
    res = declared == n  # Bad
    res = other_declared == n  # Good
    res = narrow == n  # Good
end

# A variable that is declared more than once is a float if one of them shows it.
function reassigned(n)
    value = 1
    res = value == n  # Bad
    value = 0.5
    res = value == n  # Bad
    other = 0.5
    other = 1
    res = other == n  # Bad
end

function names_of_the_module(n)
    res = n == REFERENCE_VALUE  # Bad
    res = n == TOLERANCE  # Bad
    res = n == SCALE  # Bad
    res = n == ratio_limit  # Bad
    res = n != REFERENCE_VALUE  # Bad
    res = n == MAX_COUNT  # Good
    res = n == undeclared  # Good
end

function hides_the_names_of_the_module(n, SCALE)
    TOLERANCE = 1
    res = n == SCALE  # Good
    res = n == TOLERANCE  # Good
    res = n == REFERENCE_VALUE  # Bad
end

function declares_what_another_function_uses()
    secret = 0.5
    return secret
end

function does_not_see_the_variables_of_another_function(n)
    res = n == secret  # Good
end

function closures(n)
    limit = 0.5
    count = 1
    inner(m) = m == limit  # Bad
    res = filter(m -> m == limit, n)  # Bad
    res = filter(m -> m == count, n)  # Good
    res = filter((m::Float64) -> m == n, n)  # Bad
    res = filter((m, limit) -> m == limit, n)  # Good
    res = map(n) do (m::Float64)
        m == n  # Bad
    end
    res = map(n) do m
        m == limit  # Bad
    end
    res = map(n) do limit
        limit == n  # Good
    end
    function nested(count)
        return count == limit  # Bad
    end
    function nested_hides(limit)
        return limit == n  # Good
    end
end

function variables_that_depend_on_each_other(n)
    first_value = second_value
    second_value = first_value
    res = first_value == n  # Good
    third_value = third_value + 0.1
    res = third_value == n  # Bad
    fourth_value = fifth_value
    fifth_value = fourth_value / 2
    res = fourth_value == n  # Bad
end

# The syntax of the comparison does not matter.
function places_of_the_comparison(x, list)
    if x == 0.1  # Bad
        res = 1
    elseif x != 0.2  # Bad
        res = 2
    end
    while x == 0.1  # Bad
        x += 1
    end
    res = x == 0.1 ? 1 : 2  # Bad
    res = [item for item in list if item == 0.1]  # Bad
    res = filter(item -> item == 0.1, list)  # Bad
    res = (x == 0.1)  # Bad
    res = x == 0.1 && x != 0.2  # Bad x2
    res = f(x == 0.1)  # Bad
    return x == 0.1  # Bad
end

# These are not compared as a whole.
function not_checked(x, y)
    res = x .== 0.1  # Good
    res = x .!= 0.1  # Good
    res = isequal(x, 0.1)  # Good
    res = x == y == 0.1  # Good
    res = x == 0.1 == true  # Good
end

# The default tolerance of isapprox is relative, so the comparison with zero needs an atol.
function comparisons_with_zero(x, n, a::Float64, b::Int)
    res = x == 0.0  # Bad, zero
    res = x != 0.0  # Bad, zero
    res = x ≠ 0.0  # Bad, zero
    res = 0.0 == x  # Bad, zero
    res = x == -0.0  # Bad, zero
    res = x == 0.0f0  # Bad, zero
    res = x == 0e0  # Bad, zero
    res = x == 0x0p0  # Bad, zero
    res = x == zero(Float64)  # Bad, zero
    res = a == 0  # Bad, zero
    res = 0 == a  # Bad, zero
    res = a == zero(a)  # Bad, zero
    res = n / 2 == 0  # Bad, zero
    res = x + 0.1 == 0  # Bad, zero
    res = x == 0.1  # Bad
    res = a == 1  # Bad
    res = zero + 0.1 == x  # Bad
    res = x == 0.0 || x == 0.1  # Bad, zero and Bad
    res = x == 0  # Good
    res = b == 0  # Good
    res = x == zero(Int)  # Good
    res = x == zero(x)  # Good
    res = isapprox(x, 0.0; atol = 1e-12)  # Good
    res = abs(x) < 1e-12  # Good
end

# One random number is a float, and an array of them is not.
function random_values(x, rng, n)
    res = x == rand(Float64)  # Bad
    res = x == randn(Float32)  # Bad
    res = x == rand(rng, Float64)  # Bad
    res = x == rand(Float64, 3)  # Good
    res = x == randn(Float64, n, n)  # Good
    res = x == rand(rng, Float64, 3)  # Good
    res = x == rand(rng)  # Good
    values = rand(Float64, 10, 10)
    res = values == x  # Good
    sample = rand(Float64)
    res = sample == x  # Bad
end

# The operation that updates a variable gives a float, as the assignment of a float does.
function updates(x, n)
    total = 0
    total += 0.5
    res = total == x  # Bad
    ratio = 1
    ratio /= n
    res = ratio == x  # Bad
    scale = 1
    scale *= 0.5
    scale -= 1
    res = scale == x  # Bad
    power = 2
    power ^= 0.5
    res = power == x  # Bad
    sum_of_floats = 0
    sum_of_floats += n / 2
    res = sum_of_floats == x  # Bad
    accumulated = 0
    for i in n
        accumulated += 0.1
    end
    res = accumulated == x  # Bad
    float_to_start = 0.5
    float_to_start += 1
    res = float_to_start == x  # Bad
    res = (total += 0.5) == x  # Bad
    count_of_ints = 0
    count_of_ints += 1
    res = count_of_ints == x  # Good
    res = (count_of_ints += 1) == x  # Good
    half = 8
    half ÷= 2
    half %= 3
    res = half == x  # Good
    unknown_update = 0
    unknown_update += n
    res = unknown_update == x  # Good
    rational = 1
    rational //= 2
    res = rational == x  # Good
    bits = 1
    bits <<= 2
    bits |= 1
    res = bits == x  # Good
end

# The update of the elements of an array, and the broadcasting update, are not a float.
function updates_of_arrays(x, n)
    values = zeros(3)
    values .+= 0.5
    values ./= 2
    res = values == x  # Good
    items = [0, 0, 0]
    items[1] += 0.5
    res = items == x  # Good
    state = Dict(:level => 0)
    state[:level] += 0.5
    res = state == x  # Good
end

updated_global = 0.5
integer_global = 0
float_to_be_global = 0
# An update does not hide the variable of the scope around, and it counts as one of its values.
function updates_a_global(x)
    global updated_global, integer_global, float_to_be_global
    updated_global += 1
    integer_global += 1
    float_to_be_global += 0.5
    res = updated_global == x  # Bad
    res = integer_global == x  # Good
    res = float_to_be_global == x  # Bad
end

function updates_the_variable_around(x)
    seen = 0.5
    counted = 0
    res = seen == x  # Bad
    res = counted == x  # Good
    inner() = seen == x  # Bad
    other() = counted == x  # Good
    inner_update() = (seen += 1; seen == x)  # Bad
    inner_integer() = (counted += 1; counted == x)  # Good
end

# The update in a function, a lambda or a block changes the variable of the function around.
function updates_in_the_scopes_inside(x, list)
    gathered = 0
    add() = (gathered += 0.5)
    res = gathered == x  # Bad
    in_a_lambda = 0
    foreach(i -> in_a_lambda += 0.5, list)
    res = in_a_lambda == x  # Bad
    in_a_block = 0
    foreach(list) do i
        in_a_block /= 2
    end
    res = in_a_block == x  # Bad
    deeper = 0
    function outer_function()
        inner_function() = (deeper += 0.5)
    end
    res = deeper == x  # Bad
    tally = 0
    bump() = (tally += 1)
    res = tally == x  # Good
    broadcast_update = 0
    scale_all() = (broadcast_update .+= 0.5)
    res = broadcast_update == x  # Good
    hidden = 0
    hide() = (local hidden = 1; hidden += 0.5)
    res = hidden == x  # Good
    shadowed = 0
    shadow(shadowed) = (shadowed += 0.5)
    res = shadowed == x  # Good
    shadowed_by_a_lambda = 0
    foreach(shadowed_by_a_lambda -> shadowed_by_a_lambda += 0.5, list)
    res = shadowed_by_a_lambda == x  # Good
end

shared_total = 0
function adds_to_the_shared_total(x)
    global shared_total
    shared_total += 0.5
end
function reads_the_shared_total(x)
    return shared_total == x  # Bad
end

# A zero that is a qualified call gets the message for zero too.
function qualified_zero(x)
    res = x == Base.zero(Float64)  # Bad, zero
    res = x == Base.zero(Int)  # Good
end

# The qualified name of a constant is a float too.
function qualified_constants(x)
    res = x == Base.pi  # Bad
    res = x == Base.MathConstants.ℯ  # Bad
    res = x == Base.unknown_constant  # Good
end

# The variables of a destructuring have the values that the code shows for them.
function destructuring(x, obj, list)
    a, b = 0.5, 1
    res = a == x  # Bad
    res = b == x  # Good
    (c, d) = (1, 0.5)
    res = c == x  # Good
    res = d == x  # Bad
    e, (f, g) = 1, (2, 0.5)
    res = f == x  # Good
    res = g == x  # Bad
    h::Float64, i = list
    res = h == x  # Bad
    res = i == x  # Good
    j, rest... = 0.5, 1, 2
    res = j == x  # Bad
    res = rest == x  # Good
    k, l = sincos(0.5)
    res = k == x  # Good
    (; m, n) = obj
    res = m == x  # Good
    p = 0.5
    q = 1
    p, q = q, p
    res = p == x  # Bad
    local r, s = 0.5, 1
    res = r == x  # Bad
    res = s == x  # Good
end

# A destructuring declares its variables, so they hide the ones of the module.
hidden_float = 0.5
function destructuring_hides_a_variable(x)
    hidden_float, other = 1, 2
    return hidden_float == x  # Good
end

# A chain of + or * is one call with all the operands, and the other operators nest.
function chains_of_operators(x, a, b, c, price, quantity)
    res = x == a + b + 0.5  # Bad
    res = x == 0.5 + a + b  # Bad
    res = x == a + 0.5 + b  # Bad
    res = x == a + b + c + 0.5  # Bad
    res = x == a * b * 0.5  # Bad
    res = x == price * quantity * 1.1  # Bad
    res = a + b + 0.5 != x  # Bad
    res = x == -(a + b + 0.5)  # Bad
    res = x == a - b - 0.5  # Bad
    res = x == a + b - 0.5  # Bad
    total = price * quantity * 1.1
    res = total == x  # Bad
    res = x == a + b + 1  # Good
    res = x == a + b + c  # Good
    res = x == a * b * 2  # Good
    res = x == a ++ b ++ 0.5  # Good
    res = x == zero + a + 0.1  # Bad
    res = x == zero(Float64) + a + 1  # Bad
end

# Text that only looks like a comparison.
message = "x == 0.1"  # Good
# res = x == 0.1

end # module UseIsapproxForComparingFloatingPointValues
