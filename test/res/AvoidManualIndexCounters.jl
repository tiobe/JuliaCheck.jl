numbers_vec = ["one", "two", "three"]

# Bad: a counter that has the number of the iteration, and that is used in the loop
index = 0
for number in numbers_vec
    index += 1  # Bad: starts at 0, increased first
    println("$index $number")
end

position = 1
for number in numbers_vec
    println("$position $number")
    position += 1  # Bad: starts at 1, increased last
end

step = 0
for number in numbers_vec
    step = step + 1  # Bad: written out
    println(step, number)
end

rank = 0
for number in numbers_vec
    rank = 1 + rank  # Bad: written out, the other way around
    println(rank, number)
end

function label_all(names, labels)
    label_index = 0
    separator = ", "
    for name in names
        label_index += 1  # Bad: in a function, with a statement between the start and the loop
        println(labels[label_index], separator, name)
    end
    return nothing
end

function print_table(table)
    for row in table
        column = 0
        for cell in row
            column += 1  # Bad: inner loop, the counter starts again for each row
            println(column, cell)
        end
    end
    return nothing
end

number_of_item = 0
for (key, value) in Dict(1 => 2)
    number_of_item += 1  # Bad: variable of the loop is a tuple
    println(number_of_item, key, value)
end

first_index = 0
second_index = 0
for number in numbers_vec
    first_index += 1  # Bad: two counters
    second_index += 1  # Bad: two counters
    println(first_index, second_index, number)
end

again = 0
for number in numbers_vec
    again += 1  # Bad: the counter is set again after the loop, so its last value is not used
    println(again, number)
end
again = 0

# Good: the counter is used after the loop, where it has no replacement
total = 0
for number in numbers_vec
    total += 1
    println(total, number)
end
println("There were $total")

# Good: the counter is increased only for some of the elements
selected = 0
for number in numbers_vec
    if number != "two"
        selected += 1
        println(selected, number)
    end
end

selected = 0
for number in numbers_vec
    number == "two" || (selected += 1)
    println(selected, number)
end

# Good: a `continue` before the increase skips it for some of the elements
kept = 0
for number in numbers_vec
    number == "two" && continue
    kept += 1
    println(kept, number)
end

# Good: another step, another operation, or a broadcast
by_two = 0
for number in numbers_vec
    by_two += 2
    println(by_two, number)
end

countdown = 0
for number in numbers_vec
    countdown -= 1
    println(countdown, number)
end

broadcasted = 0
for number in numbers_vec
    broadcasted .+= 1
    println(broadcasted, number)
end

# Good: the counter does not start at 0 or at 1, or it is not known to start there
offset = 10
for number in numbers_vec
    offset += 1
    println(offset, number)
end

start = length(numbers_vec)
for number in numbers_vec
    start += 1
    println(start, number)
end

function continue_counting(numbers, start_index)
    for number in numbers
        start_index += 1
        println(start_index, number)
    end
    return nothing
end

typed::Int = 0
for number in numbers_vec
    typed += 1
    println(typed, number)
end

counter_far = 0
println(counter_far)
for number in numbers_vec
    counter_far += 1
    println(counter_far, number)
end

# Good: the counter is not the number of the iteration: it is the number minus one, or plus one
zero_based = 0
for number in numbers_vec
    println(zero_based, number)
    zero_based += 1
end

shifted = 1
for number in numbers_vec
    shifted += 1
    println(shifted, number)
end

# Good: the counter is not read, or it is only a name that is not a variable
tally = 0
for number in numbers_vec
    tally += 1
    println(number)
end

named = 0
for number in numbers_vec
    named += 1
    println(number, named = 1)
end

fielded = 0
for number in numbers_vec
    fielded += 1
    println(number.fielded, :fielded)
end

# Good: the counter is assigned somewhere else in the loop
reset = 0
for number in numbers_vec
    reset += 1
    if number == "two"
        reset = 0
    end
    println(reset, number)
end

for number in numbers_vec
    same = 0
    same += 1
    println(same, number)
end

shared = 0
for number in numbers_vec
    shared += 1
    for letter in number
        shared += 1
    end
    println(shared, number)
end

# Good: a loop that has the indices already, or that is not a loop over a collection
range_index = 0
for number in 1:3
    range_index += 1
    println(range_index, number)
end

each_index = 0
for number in eachindex(numbers_vec)
    each_index += 1
    println(each_index, number)
end

axes_index = 0
for number in axes(numbers_vec, 1)
    axes_index += 1
    println(axes_index, number)
end

keys_index = 0
for number in keys(numbers_vec)
    keys_index += 1
    println(keys_index, number)
end

pairs_index = 0
for (pair_key, number) in pairs(numbers_vec)
    pairs_index += 1
    println(pairs_index, number)
end

enumerated = 0
for (enumerated_position, number) in enumerate(numbers_vec)
    enumerated += 1
    println(enumerated, number)
end

while_index = 0
while while_index < 3
    while_index += 1
    println(while_index)
end

# Good: two iterations in one loop
nested_index = 0
for number in numbers_vec, letter in "ab"
    nested_index += 1
    println(nested_index, number, letter)
end

# Good: the loop does not use its variable, or it uses the name of the counter
unused_variable = 0
for number in numbers_vec
    unused_variable += 1
    println(unused_variable)
end

for _ in numbers_vec
    ignored = 0
    ignored += 1
    println(ignored)
end

# Good: with `enumerate`
for (item_index, number) in enumerate(numbers_vec)
    println("$item_index $number")
end

# Not reported: a loop that is the argument of a macro, and a counter that is not a name
macro_index = 0
@inbounds for number in numbers_vec
    macro_index += 1
    println(macro_index, number)
end

counters = [0]
for number in numbers_vec
    counters[1] += 1
    println(counters[1], number)
end

# Good: the counter starts at a negative number
below_zero = -1
for number in numbers_vec
    below_zero += 1
    println(below_zero, number)
end

# Bad: a `continue` of an inner loop does not skip the increase of the outer loop
function number_rows(rows)
    row_index = 0
    for row in rows
        for cell in row
            cell == 0 && continue
            println(cell)
        end
        row_index += 1  # Bad: the `continue` belongs to the inner loop
        println(row_index, row)
    end
    return nothing
end

# Good: a `continue` of the loop itself, even if there is one in an inner loop as well
function number_non_empty_rows(rows)
    filled_index = 0
    for row in rows
        for cell in row
            cell == 0 && continue
            println(cell)
        end
        isempty(row) && continue
        filled_index += 1
        println(filled_index, row)
    end
    return nothing
end

# Good: a `continue` of the loop itself, in an `if` after an inner loop that has none
function number_big_rows(rows)
    big_index = 0
    for row in rows
        for cell in row
            println(cell)
        end
        if length(row) < 2
            continue
        end
        big_index += 1
        println(big_index, row)
    end
    return nothing
end
