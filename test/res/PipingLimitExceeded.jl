module PipingLimitExceeded

# Do not use a pipe to pass a value to a function.
println(my_var)  # Good
my_var |> println  # Bad: value

# Limit the operators to two per expression, in any mix of the two pipe operators.
func1(my_var)  # Good
func1(my_var) |> func2  # Good
func1(my_var)  |> func2  |> func3  # Good
func1(my_var)  |> func2 .|> func3  # Good
func1(my_var) .|> func2  |> func3  # Good
func1(my_var) .|> func2 .|> func3  # Good

func1(my_var)  |> func2  |> func3  |> func4  # Bad: limit
func1(my_var)  |> func2  |> func3 .|> func4  # Bad: limit
func1(my_var)  |> func2 .|> func3  |> func4  # Bad: limit
func1(my_var)  |> func2 .|> func3 .|> func4  # Bad: limit
func1(my_var) .|> func2  |> func3  |> func4  # Bad: limit
func1(my_var) .|> func2  |> func3 .|> func4  # Bad: limit
func1(my_var) .|> func2 .|> func3  |> func4  # Bad: limit
func1(my_var) .|> func2 .|> func3 .|> func4  # Bad: limit
func1(my_var) |> func2 |> func3 |> func4 |> func5 |> func6  # Bad: limit

# A chain that is too long, and starts with a value, is reported for both reasons.
my_var |> func1 |> func2 |> func3  # Bad: limit, value

# These start with a value.
42 |> string  # Bad: value
"text" |> uppercase  # Bad: value
[3, 1, 2] .|> sqrt  # Bad: value
(1, 2) |> sum  # Bad: value
my_var.field |> func1  # Bad: value
my_var[1] |> func1  # Bad: value
my_var + 1 |> func1  # Bad: value
1:3 |> collect  # Bad: value
result = my_var |> func1  # Bad: value
1im |> abs  # Bad: value
1.0im .|> abs  # Bad: value
'a' |> uppercase  # Bad: value
2my_var |> func1  # Bad: value
2pi |> func1  # Bad: value
2(my_var + 1) |> func1  # Bad: value
[1 2] |> func1  # Bad: value
[1 2; 3 4] |> func1  # Bad: value
[1;; 2] |> func1  # Bad: value
[x for x in my_vars] |> func1  # Bad: value
:sym |> string  # Bad: value
`ls` |> read  # Bad: value
Vector{Int} |> string  # Bad: value
my_var.a.b |> func1  # Bad: value
my_var[1][2] |> func1  # Bad: value
my_var.field[1] |> func1  # Bad: value

# These start with a function call.
func1(my_var) |> func2  # Good
func1.(my_vars) |> func2  # Good
my_object.method(my_var) |> func2  # Good
@my_macro(my_var) |> func2  # Good
func1(my_var)[1] |> func2  # Good
func1(my_var).field |> func2  # Good
func1(my_var)[1].field |> func2  # Good
my_module.func1(my_var)[1] |> func2 |> func3  # Good
@my_macro(my_var)[1] |> func2  # Good
(func1 ∘ func2)(my_var) |> func3  # Good
result = func1(my_var) |> func2  # Good
result = func1(my_var) |> func2 |> func3 |> func4  # Bad: limit

# The chain is counted per expression: a pipe inside a call starts a chain of its own.
func1(func2(my_var) |> func3 |> func4) |> func5  # Good
func1(func2(my_var) |> func3 |> func4 |> func5) |> func6  # Bad: limit
func1(my_var) |> (func2 |> func3 |> func4)  # Bad: limit

# A chain that spans several lines.
result = func1(my_var) |>
    func2 |>
    func3 |>  # Bad: limit
    func4
result = func1(my_var) |>
    func2 |>
    func3  # Good

# Other uses of the operator, and of functions.
reduce(|>, functions)  # Good
transformed = map(x -> func1(x) |> func2, my_vars)  # Good

function my_function(my_var)
    return func1(my_var) |> func2 |> func3 |> func4  # Bad: limit
end

end # module PipingLimitExceeded
