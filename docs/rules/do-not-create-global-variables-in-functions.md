# `do-not-create-global-variables-in-functions`

Create global variables at the module level.

Severity: 3

## Goal

The usual way to create a global variable is to define it at the module level. Julia also lets a function create a global variable that is not a constant, with `global NAME = value`. That adds two hidden states, on top of the state of the object itself: one in which the variable does not exist yet, and one in which it does, depending on whether the function was called. Create the variable at the module level, where a reader looks for it, and let the function only change it.

> Rationale: readability, maintainability.

## What is reported

- A `global` statement with an assignment in a function, for a name that the module does not have at its level. The variable is reported, and the message says that the function creates it. A statement can create more than one variable, `global first, second = 1, 2`, and each one is reported.
- Functions of every form: `function`, the short form `f() = (global x = 1)`, an anonymous function and a `do` block.
- A typed variable, `global VALUE::Int64 = 42`.
- A name that two functions create is reported in each of them: the rule cannot know which function runs first.
- The module has a name when it defines it at its level, which is the case for an assignment or a typed declaration, a function, a macro, a struct, an abstract or primitive type, a module, an `import` or `using`, and a macro call that is given the name: `@enum Color red green` defines `red` and `green`. A `global` statement at the module level, or in a loop at that level, defines the names it gives a value to as well. The order does not matter, so a function can come before the definition.

Not reported:

- A function that changes a global that the module has, `global counter = 2` or `global counter += 1`. Nothing is created, so the global is left to the rule `avoid-global-variables`.
- A `global` statement that gives no value, `global counter`, and one that changes a field or an element, `global settings.path = "a"`, `global values[1] = 2`. The rule `no-global-in-functions-unless-changed` reports a declaration of a global that the module has, when the function does not assign it.
- A constant, `global const LIMIT = 1` and `const global LIMIT = 1`. Julia does not allow either in a function, so there is nothing to report.
- A `global` statement that is not in a function: it is at the module level already, as in a loop at the top level of the file. The rule `no-global-keyword-in-global-scope` reports the keyword there.
- A global that is created with `@eval`, `Core.eval` or `setglobal!`.

The rule goes over one file at a time. A name that the module only gets in another file, as in a file that the module includes, or in the file that includes this one, is not seen, so a function that changes it is reported as if it created it. The code is reported either way: by this rule, and not by `avoid-global-variables`. This is what makes the two rules complementary. Every global is reported by one of them and not by both: a global that a function creates is reported by this rule, and all the other globals are reported by `avoid-global-variables`.

## Examples

**Bad style:**

```julia
module MyModule
    function create_global_var()::Nothing
        global MY_GLOBAL_VAR::Int64 = 42 # Do not create global variables in functions
        return nothing
    end
end # module MyModule
```

**Good style:**

```julia
module MyModule
    MY_GLOBAL_VAR::Int64 = 42 # Only create global variables on module level

    function update_global_var()::Nothing
        global MY_GLOBAL_VAR = 43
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

- Creating the variable at the module level, as above, gives a non-const global, which `avoid-global-variables` and `prefer-const-variables-over-non-const-global-variables` report. When a function has to change the value, a `const` that holds a `Ref` avoids both: the constant is created at the module level and never rebound, and the function changes only what it holds, with `PROCESSED[] += 1`. The type of the content is fixed too, so the compiler can optimize the code that uses it, and an assignment of another type, `PROCESSED[] = 1.5`, is an error. None of the global rules reports it. Give the constant a docstring, as `document-constants` asks.
