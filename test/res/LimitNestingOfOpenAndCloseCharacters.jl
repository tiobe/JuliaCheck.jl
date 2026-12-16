# Bad: six pairs are nested, the fourth is where it becomes too much
println(join(sort([abs(rand(Int64)) % 10 for i::Int64 in range(1, 5)]), ", "))

# Bad: the quotation marks and the interpolation count as pairs
println("Total: $(sum(values))")

# Bad: only one violation for an expression, with the deepest level
result = first(sort(collect(filter(x -> abs(x) > 1, [[[1, 2], [3, 4]], [[5, 6], [7, 8]]]))))

# Bad: each kind of pair, and parentheses that are not a call
nested = [{[(1, 2)]}]
total = ((((1 + 2) * 3) + 4) * 5)
function parse_all(table::Dict{String, Vector{Tuple{Int, Int}}})
    return table
end

# Bad: the statements in a body are expressions of their own, and so is the line around it
run_all(first(sort(map(handler -> begin
    first(sort(collect(unique(handler))))
    return handler
end, handlers))))

# Good: three pairs are fine
println(join(sort(values), ", "))
println("Total: $total")
values = map(rand(Int, 5)) do n
    abs(n) % 10
end

sort!(values)
join(values, ", ") |> println

# Good: pairs that follow each other, and the text in strings, comments and characters
element = table[1][2][3][4]
call = make(1)(2)(3)(4)
text = "(((("
character = '('
pattern = raw"(((("
# Not code: f(g(h(i(1))))
