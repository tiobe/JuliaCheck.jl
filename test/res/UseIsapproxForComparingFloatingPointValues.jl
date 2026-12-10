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

# Text that only looks like a comparison.
message = "x == 0.1"  # Good
# res = x == 0.1

end # module UseIsapproxForComparingFloatingPointValues
