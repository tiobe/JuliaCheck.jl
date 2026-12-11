module AvoidNonAsciiCharacters

# Bad style, from the rule description: three operators outside ASCII.
bad = [e for e::Int64 ∈ [1, 2, 3] if e ∉ [3, 4, 5] && e ≠ 1]

# Good style: the same code in ASCII, where `!=` is the ASCII spelling of `≠`.
good = [e for e in [1, 2, 3] if !in(e, [3, 4, 5]) && e != 1]

# Identifiers, and two characters in a single identifier: one violation each.
ω = range(0, 2π, length=100)
angle = sin.(2π * ω)
αβ = 1
x₁ = 2

# Operators and macro names.
less_or_equal(a, b) = a ≤ b
approximately(a, b) = a ≈ b
macro ∈(x) end

# Code in a string interpolation is code, so it is checked.
interpolated = "the value is $(ω ≥ 1)"

# Inside quoted code, which node actions do not visit.
quoted = quote
    Δ = 1
end

# Non-ASCII in comments is allowed: café, ∈, ≠, °C, 日本語.
#= A multiline comment: ∈, ≠, °C =#

# Non-ASCII in strings, characters, commands, string macros and docstrings is allowed.
text = "Temperature in °C, café, 日本語"
unit = '°'
command = `echo café`
# Interpolation in a command is exempt, unlike in a string (JuliaSyntax does not parse it).
interpolated_command = `echo café $(ω)`
pattern = r"é+"
raw_text = raw"∈ ≠"
multiline_text = """
Strings over many lines can mention ∈ and ≠ as well.
"""

"""
A docstring may use ∈, ≠, and °C.
"""
documented() = 1

# ASCII only: underscores, digits and the like are not reported.
my_variable_1 = 1
_hidden = 2

end # module AvoidNonAsciiCharacters
