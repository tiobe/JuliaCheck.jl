# Bad style
function void()::Nothing
    nothing
end

function bar()::Nothing
    println("println returns nothing")
end

function with_if(x)
    if x == 0
        return 0
    else
        println(x)
    end
end

function lengthy_function_end()::Nothing
    tuple = (
        a=1,
        b=2,
        c=3,
        d=4,
        e=5
    )
end

function trailing_commentary(x::Int64)::Nothing
    if x > 64
        return nothing
    else
        # Well, what then?
    end
end                # It gets the correct end too, even if there's trailing whitespace and comments.

function if_with_elseif_and_else_missing_if(x)::Int
    if x == 1
        println("some statement")
        println("missing return")
    elseif x == 2
        return 2
    else
        return 3
    end
end  # Bad: missing return for `if x == 1`

function if_with_elseif_and_else_missing_elseif(x)::Int
    if x == 1
        return 1
    elseif x == 2
        println("some statement")
        println("missing return")
    else
        return 3
    end
end # Bad: missing return for `elseif x == 2`

function if_with_elseif_and_else_missing_else(x)::Int
    if x == 1
        return 1
    elseif x == 2
        return 2
    else
        println("some statement")
        println("missing return")
    end
end # Bad: missing return for `else`

function if_without_else(x)::Int
    if x == 1
        return 1
    end
end # Bad: `x != 1` leaves the function without a return

function if_with_elseif_without_else(x)::Int
    if x == 1
        return 1
    elseif x == 2
        return 2
    end
end # Bad: no `else`, so `x` other than 1 and 2 leaves without a return

function if_without_else_in_else(x)::Int
    if x == 1
        return 1
    else
        if x == 2
            return 2
        end
    end
end # Bad: the `else` can leave without a return

function if_without_else_in_if(x)::Int
    if x > 0
        if x == 1
            return 1
        end
    else
        return 0
    end
end # Bad: the `if` can leave without a return

function if_without_else_last_after_other_code(x)::Int
    y = x + 1
    if y > 1
        return y
    end
end # Bad: the `if` is the last statement, and has no `else`

# Good style
function foo()::String
    return "foo!"
end

function bar()::Nothing
    println("println returns nothing")
    return nothing
end

short_hand() = "just to make sure"

function if_with_else(x)::Int
    if x == 1
        return 1
    else
        return 2
    end
end

function if_with_elseif_and_else(x)::Int
    if x == 1
        return 1
    elseif x >= 2
        if x % 2 == 0
            return 2
        else
            return 3
        end
    else
        return 4
    end
end

function if_without_else_then_return(x)::Int
    if x == 1
        return 1
    elseif x == 2
        return 2
    end
    return 0
end

function if_without_else_in_the_middle(x)::Int
    if x == 1
        println("one")
    end
    y = x + 1
    return y
end

function nested_if_with_else_in_every_branch(x)::Int
    if x > 0
        if x == 1
            return 1
        else
            return 2
        end
    else
        return 0
    end
end
