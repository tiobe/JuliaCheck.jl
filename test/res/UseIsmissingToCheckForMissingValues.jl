my_is_missing(value) = value == missing || typeof(value) ≠ Missing
my_not_missing(value) = value != missing || typeof(value) != Missing
good_is_missing(value) = ismissing(value)
bad_lhs_missing(value) = missing != (value + 3)

# A comparison with the type Missing is allowed: ismissing does not test for the type
good_is_missing_type(T) = T == Missing || T === Base.Missing

# `===` and `!==` compare identity, which is safe for missing
good_is_identical(value) = value === missing || value !== missing
