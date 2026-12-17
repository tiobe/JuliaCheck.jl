# `no-global-in-functions-unless-changed`

Use the global keyword only in functions changing a global, non-const variable.

Severity: 3

## Goal

After a global variable is defined at the module level, Julia makes it available in all the functions of the module for reading. A function needs the keyword `global` only to assign the variable: without it, `X = value` creates a local variable with the same name, and reading `X` first and assigning it second is an error. A `global X` in a function that does not assign `X` announces a change that never comes, so a reader looks for it, and may think that the variable is changed, or that it is protected from a change by accident. Use the keyword only in the functions that assign the variable.

## What is reported

- A `global` declaration of a variable, in a function that does not assign that variable. The variable is reported by its name, and the message says that the declaration is not needed. In `global first, second` each variable is judged on its own, and in `global counter, limit` with only `counter` assigned, `limit` is reported.
- A function that only reads the variable.
- A function that changes what the variable holds, and does not assign the variable: `values[1] = 2`, `settings.size = 3`, `push!(values, 4)`, `values .= 5` and `values .+= 6`. The variable is the same after them, so they do not need the keyword, and neither does `PROCESSED[] += 1` for a `const PROCESSED = Ref(0)`.
- A function that assigns the variable only in a template: `quote X = 1 end`, `:(X = 1)` and `@eval X = 1`. The code of a template does not run in the function.
- Functions of every form: `function`, the short form `f() = (global x; x)`, an anonymous function and a `do` block. A declaration in a function that is inside another function is judged by the outermost one, with everything that is in it.

A variable counts as assigned when the function, or a function in it, has one of these: `X = value`, an operator as in `X += 1`, a tuple as in `X, Y = 1, 2`, a `for` loop or a generator over `X`, `catch X`, `local X`, or a definition of a function or a struct called `X`. In the arguments of a macro call, a change of a field or an element counts too, as `@reset X.size = 1` assigns `X`, because a macro can do anything. An assignment in a template does not count: `quote X = 1 end`, `:(X = 1)` and `@eval X = 1` do not run in the function, and `@eval` assigns the variable of the module without the keyword. What is interpolated in a template with `$`, as in `quote $(X = 1) end`, runs in the function and counts. The rule reports a declaration only when it is sure that the function does not assign the variable.

Not reported:

- A variable that the function assigns, in the `global` statement itself, `global counter = 1` and `global counter += 1`, or anywhere in the function.
- A variable that the module does not have at its level: the declaration may be what makes it, or the module may get it from a file that is not known, as one that it includes. The rule `avoid-global-variables` reports the declaration instead. A module has a name at its level when it defines it there, as `do-not-create-global-variables-in-functions` describes.
- A `global` statement that is not in a function. The rule `no-global-keyword-in-global-scope` reports the keyword there.
- A `global` declaration in `quote` and `@eval` code, which is a template and does not run where it is written.

The rule goes over one file at a time. The rule `avoid-global-variables` leaves out what this rule reports, so that every global declaration in a function is reported by one of them and not by both: this rule reports a declaration that the function does not need, `avoid-global-variables` reports the rest.

## Examples

**Bad style:**

```julia
module MyModule
    MY_GLOBAL_VAR::Int64 = 42

    function read_access()::Nothing
        global MY_GLOBAL_VAR
        # The line above announces the intent to change MY_GLOBAL_VAR, ...
        # ...but no such change is implemented.
        println("MY_GLOBAL_VAR equals ", MY_GLOBAL_VAR)
        return nothing
    end
end # module MyModule
```

**Good style:**

```julia
module MyModule
    MY_GLOBAL_VAR::Int64 = 42

    function read_access()::Nothing
        # Global is not used in this function; read access only.
        println("MY_GLOBAL_VAR equals ", MY_GLOBAL_VAR)
        return nothing
    end

    function write_access()::Nothing
        global MY_GLOBAL_VAR
        # Julia requires the global keyword here to change the variable
        MY_GLOBAL_VAR = 888
        return nothing
    end
end # module MyModule
```

**Good style:** a constant that holds a `Ref`, for a value that functions change

```julia
"The number of items that were processed."
const PROCESSED = Ref{Int64}(0)

function count_item()::Nothing
    PROCESSED[] += 1
    return nothing
end
```

## Notes

- The variable in the first two examples is a non-const global, which `avoid-global-variables` and `prefer-const-variables-over-non-const-global-variables` report. They are there to show the keyword. A `const` that holds a `Ref`, as in the last example, needs no `global` at all: the function changes only what the constant holds.
- `do-not-create-global-variables-in-functions` reports a function that creates a global variable, with `global NAME = value` for a name that the module does not have.
