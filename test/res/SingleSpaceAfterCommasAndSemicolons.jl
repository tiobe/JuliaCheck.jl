function silly_recipe()
    ham ,bacon,eggs = get_ingredients()
    printstyled("Silly recipe:" ;bold=true , underline=true)
    printstyled("Ham ",ham, " bacon " ,   bacon,
                " eggs ", eggs;
                bold=true ,underline=false , underline=false)
    return nothing
end
fck(;) = π

# Semicolons that concatenate along more dimensions do not separate statements.
cube = [1 2;;; 3 4]
column = [1;; 2]
typed_cube = Int[1 2;;; 3 4]
matrix = [7;;]
empty = [;;]
continued = [1 2;;
    3 4]
no_space = [1;; 2;;3] # Bad: no space after the last `;`
