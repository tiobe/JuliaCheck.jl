module UseParenthesesInCompoundBooleanExpressions

# The examples of the rule.
res = a && b  || c  # Bad
res = (a && b) || c  # Good
res = a && (b || c)  # Good

# Only one operator, or the same one, needs no parentheses.
res = a || b  # Good
res = a && b  # Good
res = a || b || c  # Good
res = a && b && c  # Good
res = a || b || c || d  # Good

# The other order, and longer mixes.
res = a || b && c  # Bad
res = a || b && c || d  # Bad
res = a && b && c || d  # Bad
res = a || b || c && d && e  # Bad
res = a && b || c && d  # Bad x2
res = a && b || c || d && e  # Bad x2
res = a || b && c || d && e || f  # Bad x2

# Parentheses around all the mixed operands, or around some of them.
res = (a && b) || (c && d)  # Good
res = (a || b) && (c || d)  # Good
res = (a && b) || c && d  # Bad
res = a && b || (c && d)  # Bad
res = a && (b || c) && d  # Good
res = (a && b) || (c && d) || (e && f)  # Good

# Parentheses must be around the mixed operand, not around the whole expression.
res = (a && b || c)  # Bad
res = ((a && b) || c)  # Good
res = (a && b || c) && d  # Bad
res = ((a && b) || c) && d  # Good
res = (a && (b || c))  # Good
res = (((a && b) || c))  # Good

# The operands may be anything.
res = !a && !b || c  # Bad
res = !(a && b) || c  # Good
res = x > 1 && y < 2 || z == 3  # Bad
res = (x > 1 && y < 2) || z == 3  # Good
res = isempty(list) || first(list) > 1 && last(list) < 9  # Bad
res = isempty(list) || (first(list) > 1 && last(list) < 9)  # Good
res = a[1] && b.c || d[e && f]  # Bad

# An expression inside a call, an index or a function is an expression of its own.
res = func(a && b || c)  # Bad
res = func(a && b) || c  # Good
res = func((a && b) || c)  # Good
res = func(a && b || c, d || e && f)  # Bad x2
res = [a && b || c, d]  # Bad
res = filter(x -> x > 1 && x < 5 || x == 9, list)  # Bad
res = filter(x -> (x > 1 && x < 5) || x == 9, list)  # Good

# Where the expression is.
if a && b || c  # Bad
    res = 1
elseif (a && b) || c  # Good
    res = 2
end
while a || b && c  # Bad
    res = 1
end
res = a && b || c ? 1 : 2  # Bad
res = (a && b) || c ? 1 : 2  # Good
res = a && b ? 1 : 2  # Good

function my_function(a, b, c)
    return a && b || c  # Bad
end

function my_other_function(a, b, c)
    return (a && b) || c  # Good
end

# An expression that spans several lines.
res = a &&  # Bad
    b || c
res = (a &&
    b) || c  # Good
res = a ||
    b && c  # Bad
res = (
    a &&
    b
) || c  # Good
res = a ||  # A comment between the operator and the operand.
    b && c  # Bad
res = a ||
    (b &&  # Bad
     c ||
     d)

# Not the boolean operators: the bitwise operators and the functions.
res = a & b | c  # Good
res = a && b | c  # Good
res = a | b && c  # Good
res = xor(a, b) || c && d  # Bad
res = xor(a, b) || xor(c, d)  # Good

# The operators are also used to run code only on a condition.
isdir(path) || mkpath(path)  # Good
isfile(path) && rm(path)  # Good
x > 0 && y > 0 || error("The values are not positive.")  # Bad
(x > 0 && y > 0) || error("The values are not positive.")  # Good

# Text that only looks like the operators.
message = "a && b || c"  # Good
# res = a && b || c

end # module UseParenthesesInCompoundBooleanExpressions
