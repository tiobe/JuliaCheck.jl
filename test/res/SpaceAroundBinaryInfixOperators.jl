# Bad style:
x=42*z*exp(ln(2)*3)
x = [1 2 3] .+4.0.+7
x[(15 + 10):(70+10)]

# Good style:
x = 42 * z * exp(ln(2) * 3)
x = [1 2 3] .+ 4.0 .+ 7
x[15+10:70+10]

vec = [x for x in 1:10]
struct MyStruct
    a::Int
    b::Float64
    c::String
end

function manipulation_station(x; y=3)
    s = MyStruct(1+2, 3.0*4.0, "hello"*", world")

    x = s.a + 8 +y^2
    y= 9
    z = 1+ -y
    w = 1+-y ^ 2
    a = 1 *  2 *3

    x[a⪻b] = 1 # good
    x[a ⪻z] = 2 # bad
    x[w ⪻ z] = 3 # bad
end

function calc_the_answer() ::Bool
    manipulation_station(1, y=2)
    a = 1 +2
    b = 3  +  4
    c = 5 +  6
    res = a ⪶ b || a⪻ b
    return res
end

function return_bool()::Bool
    return true &&false ||  # Comment here
    true && false           # Second comment here
end

struct MyInt <: Integer
    value::Integer
end

# No spaces around the '=' of keyword arguments, default values and named tuples, as
# avoid-extraneous-whitespace-between-open-and-close-characters asks.
call_with_keywords(1, rows=2, cols=3)
call_with_keywords(1, rows = 2)
function with_default(a=1, b::Int=2; c=3) end
(a=1, b=2)
(x, y=2) -> x
# An assignment has spaces, also when it is between parentheses of its own.
x=10
call_with_keywords((rows=2))
@m(rows=2)

# A call or an anonymous function in an index takes spaces again.
values[f(i + 1)]
values[map(x -> x + 1, 1:2)]
values[f.(i + 1)+1]
values[f(others[i+1]) .+ 1]
f(a + b)[1]

# Bad: without spaces in a call, and with spaces in the index around it
values[f(i+1)]
values[map(x->x, 1:2)]
values[f(i) + 1]
values[f(others[i + 1])]

# The brackets of a typed array are not an index.
struct Point end
Float64[x + 1, y]
Base.Int[x + 1]
Vector{Int}[a .+ b]
Point[x == 1]
values[Int[i + 1][1]+1]
Float64[values[i+1], x + 1]

# Bad: the same rules as elsewhere hold in them
Float64[x+1]
# Bad: the name of a variable is not that of a type
Points[x + 1]
