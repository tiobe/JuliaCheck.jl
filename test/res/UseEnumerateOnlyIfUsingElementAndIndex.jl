numbers_vec = ["one", "two", "three"]

# Bad: the index is not used
for (index, number) in enumerate(numbers_vec)  # Bad: loop
    println(number)
end

for (index, number) in Base.enumerate(numbers_vec)  # Bad: qualified name
    println(number)
end

for (index, number) in Iterators.enumerate(numbers_vec)  # Bad: qualified in Iterators
    println(number)
end

for (_, number) in enumerate(numbers_vec)  # Bad: the index is discarded
    println(number)
end

# Bad: the element is not used
for (index, number) in enumerate(numbers_vec)  # Bad: loop
    println(index)
end

for (index, _) in enumerate(numbers_vec)  # Bad: the element is discarded
    println(index)
end

for (index, (name, value)) in enumerate(pairs_vec)  # Bad: no name of the element is used
    println(index)
end

for (index, number::String) in enumerate(numbers_vec)  # Bad: a type is not a use
    println(index, String)
end

# Bad: neither is used
for (index, number) in enumerate(numbers_vec)  # Bad: both
    println("one more")
end

# Bad: in a loop with more than one iteration, in a macro, and nested
for letter in "ab", (index, number) in enumerate(numbers_vec)  # Bad: second iteration
    println(letter, number)
end

@inbounds for (index, number) in enumerate(numbers_vec)  # Bad: loop in a macro
    println(number)
end

for row in rows
    for (column, cell) in enumerate(row)  # Bad: inner loop
        println(cell)
    end
end

# Bad: comprehensions and generators
labels = [number for (index, number) in enumerate(numbers_vec)]  # Bad: comprehension
shouted = [uppercase(number) for (index, number) in enumerate(numbers_vec) if number != ""]  # Bad: filter
sizes = Dict(number => 1 for (index, number) in enumerate(numbers_vec))  # Bad: generator
total = sum(index for (index, number) in enumerate(numbers_vec))  # Bad: element unused
pairs_of_letters = [(a, b) for (i, a) in enumerate("ab"), (j, b) in enumerate("cd")]  # Bad: two

# Bad: a do-block and an anonymous function, which take the pair apart
map(enumerate(numbers_vec)) do (index, number)  # Bad: do-block
    uppercase(number)
end

foreach(enumerate(numbers_vec)) do (index, number)  # Bad: do-block, element unused
    println(index)
end

lengths = map(((index, number),) -> length(number), enumerate(numbers_vec))  # Bad: anonymous

# Good: both are used
for (index, number) in enumerate(numbers_vec)
    println("$index $number")
end

for (index, number) in enumerate(numbers_vec)
    println(index, " ", number)
end

# Good: no enumerate
for number in numbers_vec
    println(number)
end

for index in eachindex(numbers_vec)
    println(index)
end

# Good: both are used, in all of the ways to use a name
for (index, number) in enumerate(numbers_vec)
    @show index
    printstyled(number; color = index)
    lookup[index] = number
end

for (index, number) in enumerate(numbers_vec)
    function show_both()
        return "$(index): $(number)"
    end
    println(show_both())
end

for (index, (name, value)) in enumerate(pairs_vec)
    println(index, name)
    println(value)
end

for (index, (name, value)) in enumerate(pairs_vec)
    println(index, value)
end

for (index, number::String) in enumerate(numbers_vec)
    println(index, number)
end

# Good: a name is used by the condition of a loop, or by the iteration that follows
for (index, number) in enumerate(numbers_vec), repetition in 1:index
    println(number)
end

# Good: the pair is not taken apart, so it cannot be told what is used
for pair in enumerate(numbers_vec)
    println(pair)
end

for pair in enumerate(numbers_vec)
    println(pair[2])
end

# Good: enumerate is one of many iterators, or it is not the function of Julia
for ((index, number), other) in zip(enumerate(numbers_vec), others)
    println(number, other)
end

for (index, number) in my_enumerate(numbers_vec)
    println(number)
end

for (index, number) in numbers_vec |> enumerate
    println(number)
end

for (index, number) in enumerate(numbers_vec...)
    println(number)
end

# Good: the names are used in a comprehension, a generator, a do-block and a function
labels_with_index = ["$index $number" for (index, number) in enumerate(numbers_vec)]
indexed = [number for (index, number) in enumerate(numbers_vec) if index > 1]
repeated = [number for (index, number) in enumerate(numbers_vec) for _ in 1:index]
shortest = minimum(length(number) + index for (index, number) in enumerate(numbers_vec))

map(enumerate(numbers_vec)) do (index, number)
    println("$index $number")
end

lengths_with_index = map(((index, number),) -> length(number) + index, enumerate(numbers_vec))

# Good: parameters that are not a pair taken apart
map(enumerate(numbers_vec)) do pair
    pair
end

map(enumerate(numbers_vec), numbers_vec) do (index, number), other
    println(number, other)
end

foldl(enumerate(numbers_vec); init = 0) do total, (index, number)
    total + index
end

map((index, number) -> number, numbers_vec, numbers_vec)

# Good: a loop that does not iterate over enumerate
for outer index in numbers_vec
    println(index)
end

for (key, value) in pairs(Dict(1 => 2))
    println(key)
end

# Bad: a do-block and an anonymous function, in a call that has keyword arguments too
total_length = sum(enumerate(numbers_vec); init = 0) do (index, number)  # Bad: after a semicolon
    length(number)
end

total_size = sum(enumerate(numbers_vec), init = 0) do (index, number)  # Bad: after a comma
    length(number)
end

total_letters = sum(((index, number),) -> length(number), enumerate(numbers_vec); init = 0)  # Bad: anonymous

# Good: keyword arguments, and both parts are used
total_with_index = sum(enumerate(numbers_vec); init = 0) do (index, number)
    index + length(number)
end

# Good: other arguments than the keyword arguments, so the function that is called may not
# give the pair to the do-block
sum_of_lengths = mapreduce(+, enumerate(numbers_vec); init = 0) do (index, number)
    length(number)
end

sum_with_rest = sum(enumerate(numbers_vec), others...) do (index, number)
    length(number)
end
