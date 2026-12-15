# `use-isapprox-for-comparing-floating-point-values`

Use isapprox for comparing floating point values.

Severity: 2

## Goal

A floating-point number is rounded when it is computed, so two values that are the same on paper are often not the same in the computer: `0.1 + 0.2 == 0.3` is `false`. A comparison with `==` is only true when every bit is the same, which depends on the order of the operations and on the platform. `isapprox` accepts values that are close to each other, and says what the comparison is meant to say.

## What is reported

- A comparison with `==`, `!=` or `≠` where one of the two sides is a floating-point number, as far as the code shows. The report is on the comparison.
- The code shows a floating-point number when a side is:
  - a literal, like `0.1`, `1e-3`, `1.0f0` or `0x1p-2`, or the constant `pi`, `π` or `ℯ`, also qualified as `Base.pi`;
  - a conversion or a function that gives a float, like `Float64(text)`, `float(text)`, `sqrt(value)`, `exp(value)` or `sin(value)`, or a call that is given a float type, like `parse(Float64, text)`, `convert(Float32, value)`, `zero(Float64)` or `eps(Float64)`;
  - one random number: `rand()`, `rand(Float64)` or `rand(rng, Float64)`;
  - an arithmetic operation with one of these, like `value * 0.5` or `value + 0.1`, also in a chain, like `price * quantity * 1.1`, or any division, like `total / 2`, which is a float also for integers;
  - a variable that is a float in the scope of the comparison: a parameter or a variable with a type annotation, like `speed::Float64`, a variable that is assigned one of the above, also by destructuring, like `low, high = 0.5, 1`, or that is updated with one, like `total += 0.5`, and a variable or constant of the module.
- A variable that is a float in one place and something else in another is a float: one declaration that shows it is enough.
- A comparison with zero, like `speed == 0.0`, `speed == 0` for a variable that is a float, or `speed == zero(speed)`, is reported with another message, which asks for an explicit `atol`. The tolerance of `isapprox` is relative to the size of the values, so `isapprox(speed, 0.0)` is only true for a speed of exactly zero, as `speed == 0.0` is. A tolerance in absolute terms is needed: `isapprox(speed, 0.0; atol = 1e-12)`.
- Not reported:
  - The comparisons that are not about equality, like `<` and `>=`, and the identity `===` and `!==`.
  - The comparison with `NaN` or `Inf`, which have rules of their own: `use-isnan-to-check-for-nan` and `use-isinf-to-check-for-infinite`. `isapprox` is not the answer to them.
  - A comparison of the elements of arrays, like `values .== 0.1`, and a comparison of arrays, like `rand(Float64, 3) == values`, which is not a comparison of numbers.
  - A chain of comparisons, like `low == value == 0.1`.
  - The use of `isapprox` or `≈` itself.

## Examples

**Bad style:**

```julia
function is_done(progress::Float64)
    return progress == 1.0
end

if 0.1 + 0.2 == 0.3
    println("the sum is exact")
end
```

**Bad style:**

```julia
function is_idle(speed::Float64)
    return speed == 0.0
end

function is_half(total, count)
    return total / count == 0.5
end
```

**Good style:**

```julia
function is_done(progress::Float64)
    return isapprox(progress, 1.0)
end

if isapprox(0.1 + 0.2, 0.3)
    println("the sum is close enough")
end
```

**Good style:**

```julia
function is_idle(speed::Float64)
    return isapprox(speed, 0.0; atol = 1e-12)
end

function is_empty(count::Int)
    return count == 0
end

function is_over(progress::Float64)
    return progress >= 1.0
end
```

## Notes

- Julia has no static types in the code, so the rule only reports what the code shows. The comparison `first == second` of two parameters without a type annotation is not reported, and neither is the comparison with the result of a function that is written in the project, like `value == compute()`, even if they are floats when the program runs. Add a type annotation, like `first::Float64`, to have the comparison checked.
- The rule works on one file at a time: a variable that is set in another file is not known.
- The rule does not check the tolerance of a call of `isapprox`, so `isapprox(speed, 0.0)` is not reported. For a comparison with zero it is not enough, as explained above.
- Julia also writes `isapprox(a, b)` as `a ≈ b`, and the rule accepts both. The examples use `isapprox` because `≈` is not ASCII, and `avoid-non-ascii-characters` reports it. Writing `isapprox` satisfies both rules.
- See also `use-isnan-to-check-for-nan`, `use-isinf-to-check-for-infinite` and `avoid-non-ascii-characters`.
