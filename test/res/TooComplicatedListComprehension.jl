weights_vec = [1.0, 2.0, 3.0]
prices_vec = [3.75, 2.95, 3.97]
discounts_vec = [0.05, 0.03, 0.02]
pairs_vec = [(1, (2, 3)), (4, (5, 6))]

# Bad: three variables in one pattern
total = sum([weight * price * discount for (weight, price, discount) in zip(weights_vec, prices_vec, discounts_vec)])  # Bad: the example of the rule

# Bad: three variables, in each of the shapes of the iterations
cube_vec = [i + j + k for i in 1:3, j in 1:3, k in 1:3]  # Bad: one for, three iterations

chain_vec = [a * b * c for a in 1:3 for b in 1:3 for c in 1:3]  # Bad: three for

mixed_vec = [a + b + c for a in 1:3 for (b, c) in [(1, 2)]]  # Bad: a pattern in the second for

filtered_vec = [a + b + c for a in 1:3, b in 1:3 for c in 1:3 if a < c]  # Bad: with a filter

equals_vec = [a + b + c for a = 1:3, b ∈ 1:3, c in 1:3]  # Bad: = and ∈ are loops too

nested_pattern_vec = [i + a + b for (i, (a, b)) in pairs_vec]  # Bad: a pattern inside a pattern

typed_vec = Float64[a + b + c for (a, b, c) in zip(weights_vec, prices_vec, discounts_vec)]  # Bad: typed comprehension

rest_vec = [first(rest) + a + b for (a, b, rest...) in [(1, 2, 3, 4)]]  # Bad: a splat is a variable

annotated_vec = [a + b + c for (a::Int, b::Int, c::Int) in [(1, 2, 3)]]  # Bad: types are not variables

targeted_vec = [a + b + c for (a, b, c, filled_vec[1]) in [(1, 2, 3, 4)]]  # Bad: three variables, the target is not one

multiline_vec = [  # Bad: reported at the start, however many lines it has
    weight * price * discount
    for (weight, price, discount) in zip(weights_vec, prices_vec, discounts_vec)
]

inner_vec = [[i + j + k for i in 1:2, j in 1:2, k in 1:2] for _ in 1:2]  # Bad: the inner one only

outer_vec = [[a for a in 1:2] for b in 1:2 for c in 1:2 for d in 1:2]  # Bad: the outer one only

# Good: up to two variables
squares_vec = [i^2 for i in 1:10]
odd_vec = [number for number in 1:10 if isodd(number)]
sum_vec = [i + j for i in 1:3, j in 1:3]
zip_vec = [weight * price for (weight, price) in zip(weights_vec, prices_vec)]
enumerate_vec = [(index, weight) for (index, weight) in enumerate(weights_vec)]
twice_vec = [x for x in weights_vec for x in prices_vec]
typed_squares_vec = Float64[i^2 for i in 1:10]
filtered_pairs_vec = [i + j for i in 1:3 for j in 1:3 if i < j]

# Good: a variable that is only `_` is not counted
unused_vec = [0 for (_, _, c) in [(1, 2, 3)]]
discarded_vec = [i + j for (i, _, _, j) in [(1, 2, 3, 4)]]
counted_vec = [1 for _ in 1:2, _ in 1:3, _ in 1:4]

# Good: a target that is assigned to, and not declared, is not a variable
filled_vec = zeros(Int, 3)
indexed_vec = [a + c for (a, filled_vec[1], c) in [(1, 2, 3)]]
field_vec = [a + c for (a, point.x, c) in [(1, 2, 3)]]

# Good: the variables of an inner and of an outer comprehension are not added
nested_vec = [[i + j for i in 1:2] for j in 1:2]
deep_vec = [[[i for i in 1:2] for j in 1:2] for k in 1:2]

# Good: not a list comprehension
generator_total = sum(w * p * d for (w, p, d) in zip(weights_vec, prices_vec, discounts_vec))
dict = Dict(a => b + c for (a, b, c) in [(1, 2, 3)])
for (a, b, c) in [(1, 2, 3)]
    println(a + b + c)
end
