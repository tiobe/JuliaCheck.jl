module FunctionsInBooleanExpressions

# The examples of the rule.
res = a(x) && b(x) && c(x)  # Bad
res = p && q && c(x)  # Bad

res = a(x) && b(x)  # Good
isfile("cache_file.txt") && rm("cache_file")  # Good
(!isdir("cache_dir")) && mkdir("cache_dir")  # Good

# One operator is fine, whatever it combines, and so is none.
res = a(x)  # Good
res = a(x) || b(x)  # Good
res = p && c(x)  # Good
res = c(x) || p  # Good

# Without a function call any number of operators is fine, as far as this rule goes.
res = p && q && r  # Good
res = p || q || r || s  # Good
res = (p || q) && (r || s)  # Good
res = x > 1 && y < 2 && z == 3  # Good
res = !p && !q && -x  # Good
res = x isa Int && y in values && z !== nothing  # Good
res = a.b && c.d && e[1]  # Good
res = x .> 1 && y .== 2 && z'  # Good

# The functions that are also written as operators are not function calls.
res = isa(x, Int) && in(y, values) && !isa(z, Nothing)  # Good
res = p && q && isa(x, Int)  # Good
res = isa(x, Int) && in(y, values) && a(z)  # Bad
res = isa(x, Int) && a(y) && in(z, values)  # Bad
res = isa(x, Int) && isa(a(y), Int) && q  # Bad
res = p && q && Base.isa(x, Int)  # Bad
res = p && q && x.in(y)  # Bad
res = p && q && isa.(xs, Int)  # Bad
res = p && q && isempty(x)  # Bad
res = p && q && isnothing(x)  # Bad

# The function can be in any operand: the first one, the last, or one in the middle.
res = a(x) && p && q  # Bad
res = p && a(x) && q  # Bad
res = p && q && a(x)  # Bad
res = p || q && a(x)  # Bad
res = a(x) && p || q  # Bad
res = (p || q) && a(x)  # Bad
res = p && (q || a(x))  # Bad

# A function that is not the operand, but inside it.
res = p && q && !a(x)  # Bad
res = p && q && x > a(y)  # Bad
res = p && q && v[a(x)]  # Bad
res = p && q && x.y(z)  # Bad
res = p && q && Base.a(x)  # Bad
res = p && q && T{Int}(x)  # Bad
res = p && q && a.(x)  # Bad
res = p && q && (r = a(x))  # Bad
res = p && q && "$(a(x))"  # Bad
res = p && q && [a(x) for x in xs]  # Bad
res = p && q && foreach(xs) do x  # Bad
    a(x)
end
res = p && q && a(x)(y)  # Bad

# The function is a call, not an operator: that is `+(x, y)` and not `x + y`.
res = p && q && x + y  # Good
res = p && q && x ∈ xs  # Good
res = p && q && x .+ y  # Good
res = p && q && x:y  # Good

# More operators than two do not make a difference, there is one report on the second.
res = a(x) && b(x) && c(x) && d(x) && e(x)  # Bad
res = a(x) || b(x) && c(x) || d(x)  # Bad

# Where the expression is.
if a(x) && b(x)  # Good
    res = 1
end
if a(x) && b(x) && c(x)  # Bad
    res = 1
elseif p && q && a(x)  # Bad
    res = 2
end
while p || q || a(x)  # Bad
    res = 1
end
res = p && q && a(x) ? 1 : 2  # Bad
res = a(x) && p ? 1 : 2  # Good
res = p ? q && a(x) && r : 1  # Bad
res = p && q ? a(x) : b(x)  # Good

function my_function(p, q, x)
    isempty(x) && return nothing  # Good
    p && q && println(x)  # Bad
    return p || q || a(x)  # Bad
end

short_function(p, q, x) = p && q && a(x)  # Bad

# An expression that spans several lines is reported on the line of the second operator.
res = p &&
    q &&  # Bad
    a(x)
res = p &&
    a(x)  # Good
res = a(x) ||
    p ||  # Bad
    q

# An expression inside a call, an index, or between brackets is an expression of its own.
res = func(p && q && r) || d  # Good
res = func(p && q && a(x))  # Bad
res = func(p && a(x)) && q  # Good
res = func(p && q && r) || a(x) || s  # Bad
res = [p && q && a(x)]  # Bad
res = values[p && q && r]  # Good
res = values[p && q && a(x)]  # Bad
res = (p && a(x), q && b(x))  # Good

# The code that is defined, or only built, is not called where it is written.
res = p && q && (x -> a(x))  # Good
res = p && q && (function (x) a(x) end)  # Good
res = p && q && :(a(x))  # Good
res = p && q && quote a(x) end  # Good
res = p && q && @info "message" a(x)  # Good
res = p && q && @inbounds a(x)  # Good
res = p && q && Base.@inbounds a(x)  # Good
res = p && q && @info("message")  # Good
@test p && q && a(x)  # Bad

# The bitwise operators are not boolean operators, `&&` and `||` are.
res = a(x) & b(x) & c(x)  # Good
res = a(x) | b(x) | c(x)  # Good
res = a(x) & b(x) && c(x)  # Good
res = a(x) & b(x) && c(x) && d(x)  # Bad
res = xor(a(x), b(x)) && c(x)  # Good

# The operators are also used to run code only on a condition.
isdir(path) || mkpath(path)  # Good
isfile(path) && isreadable(path) && include(path)  # Bad
p && q && include(path)  # Bad
x > 0 || return a(x)  # Good
x > 0 || y > 0 || return a(x)  # Bad
isnothing(x) || x > 0 || throw(ArgumentError("negative"))  # Bad

end # module FunctionsInBooleanExpressions
