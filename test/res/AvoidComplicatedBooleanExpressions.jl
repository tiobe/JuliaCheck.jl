module AvoidComplicatedBooleanExpressions

# The examples of the rule.
res =  a || b  ||  c || d  # Bad
res =  a && b  &&  c && d  # Bad
res = (a || b) && (c || d)  # Bad

res =  a || b  || c  # Good
res = (a || b) && c  # Good
res = (a && b) || c  # Good
res =  a &&  b && c  # Good

# One or no operator, and more than the limit, in any mix of the two operators.
res = a  # Good
res = a && b  # Good
res = a || b  # Good
res = a && b || c && d  # Bad
res = a || b && c || d  # Bad
res = a && b && c && d && e  # Bad
res = (a || b) && (c || d) && (e || f)  # Bad

# The operands do not matter, only the boolean operators between them.
res = x > 1 && y < 2 && z == 3  # Good
res = !a && !b && !c  # Good
res = isempty(list) || first(list) > 1 || last(list) < 9  # Good
res = isempty(list) || first(list) > 1 || last(list) < 9 || length(list) > 5  # Bad

# Where the expression is.
if a && b && c  # Good
    res = 1
end
if a && b && c && d  # Bad
    res = 1
end
while a || b || c || d  # Bad
    res = 1
end
res = a && b && c ? 1 : 2  # Good
res = a && b && c && d ? 1 : 2  # Bad

function my_function(a, b, c, d)
    return a || b || c || d  # Bad
end

# An expression inside a call or an index is an expression of its own.
res = func(a && b && c) || d  # Good
res = func(a && b && c && d) || e  # Bad
res = func(a || b) && func(c || d) && func(e || f)  # Good
res = values[a && b && c] || d  # Good

# An expression that spans several lines.
res = a &&
    b &&
    c &&  # Bad
    d
res = a ||
    b ||
    c  # Good

# Not boolean operators: bitwise operators, negation and the functions.
res = a & b & c & d  # Good
res = a | b | c | d  # Good
res = !a && !(!b) && !c  # Good
res = xor(a, b) && xor(c, d)  # Good

# The operators are also used to run code only on a condition.
isdir(path) || mkpath(path)  # Good
isfile(path) && isreadable(path) && include(path)  # Good

end # module AvoidComplicatedBooleanExpressions
