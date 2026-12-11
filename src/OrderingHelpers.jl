module OrderingHelpers

using Unicode

export first_out_of_order

"""
Return the index of the first name in `names` that sorts before the name ahead of it, or
`nothing` if all names are in alphabetical order.

Case does not matter (names are compared with `Unicode.normalize(..., casefold=true)`),
and names that are equal are in order. `names` can be any iterable of strings. It is
consumed lazily, so a generator is not evaluated past the first name out of order.
"""
function first_out_of_order(names)::Union{Int, Nothing}
    previous = ""
    for (index, name) in enumerate(names)
        current = Unicode.normalize(name, casefold=true)
        if current < previous
            return index
        end
        previous = current
    end
    return nothing
end

end # module OrderingHelpers
