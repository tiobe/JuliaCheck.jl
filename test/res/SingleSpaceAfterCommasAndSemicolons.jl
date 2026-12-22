function silly_recipe()
    ham ,bacon,eggs = get_ingredients()
    printstyled("Silly recipe:" ;bold=true , underline=true)
    printstyled("Ham ",ham, " bacon " ,   bacon,
                " eggs ", eggs;
                bold=true ,underline=false , underline=false)
    return nothing
end
fck(;) = π

# A comma or semicolon in a command literal or in a `var` name is text.
command = `echo a,b;c`
prefixed = sh`echo a ,b`
block = ```
echo a,b
```
var"a,b" = 1
pair(`a,b` ,command) # Bad: the comma between the arguments
