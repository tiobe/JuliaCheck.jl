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
continued = [1 2 ;;
    3 4]
commented = [1 2 ;; # the rest follows
    3 4]
not_continued = [1 ;; 2] # Bad: space before `;;` in the middle of a line
deeper = [1 2 ;;; # Bad: `;;;` does not continue a row
    3 4]
no_space = [1;; 2;;3] # Bad: no space after the last `;`

# A comma or semicolon in a command literal or in a `var` name is text.
command = `echo a,b;c`
prefixed = sh`echo a ,b`
block = ```
echo a,b
```
var"a,b" = 1
pair(`a,b` ,command) # Bad: the comma between the arguments

# No space is wanted between a comma or semicolon and the closing bracket after it.
single = (1,)
vector = [1, 2,]
typed = Dict{Int,}
call(x,)
call(x;)
nothing_named = (;)
one_named = (a=1;)
rows = [1 2;]
call(x ,) # Bad: space before the comma
call(x,;a=1) # Bad: no space after the comma
