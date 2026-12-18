module IndentationLevelOfComments

# The examples of the rule.
function foo()::Nothing
# This comment is not indented like  # Bad
# code on this line would be.  # Bad
    return nothing
end

function bar()::Nothing
        # This comment is not indented like  # Bad
        # code on this line would be.  # Bad
    return nothing
end

function baz()::Nothing
    # This comment is indented just like code  # Good
    # on this line would be.  # Good
    return nothing
end

# A comment is indented like the code that follows it, not like the code before it.
function follows(x)
    if x
        a = 1
    # Indented like the end below, but the code after it is not  # Bad
        a = 2
    end
    return a
end

# Before else, elseif, catch, finally, end and closing brackets, the comment may also be
# indented like the code before it.
function closers(x)
    if x
        a = 1
        # Like the code before the else  # Good
    # Like the else  # Good
    else
        a = 2
      # Like neither the code before the end nor the end  # Bad
    end
    # Like the code before the end  # Good
end

function tries()
    try
        risky()
        # Like the code before the catch  # Good
    # Like the catch  # Good
    catch err
        handle(err)
    # Like the finally  # Good
    finally
        cleanup()
      # Like neither the code before the end nor the end  # Bad
    end
    return nothing
end

values = [
    1,
    # Like the elements  # Good
    2,
# Like the closing bracket  # Good
]
other = foo(
    1,
        # Like neither the element nor the closing parenthesis  # Bad
)

# The body of a block that holds nothing but a comment is one level deeper than the closer.
function empty_body(x)
    if x
        # Nothing to do  # Good
    else
        # Nothing to do either  # Good
    end
    foreach(x) do item
        # Nothing to do with the item  # Good
    end
    call(
        # Nothing to pass  # Good
    )
end

# A comment after a statement of several lines belongs to the body, not to its last line.
function continued()
    value = foo(1,
                2)
    # Like the body  # Good
end

# A comment of several lines after code is aligned under its first line, as it was written.
function trailing()
    x = foo(1)  # The first line of the comment
                # goes on here  # Good
                # and here  # Good
    y = foo(2)  # The first line of another comment
               # goes on in another column  # Bad
    return x + y
end

# A comment between an expression and its continuation.
total = first_value +
    # Aligned with the second value  # Good
    second_value
total = first_value +
# Not aligned with the second value  # Bad
    second_value

# Blank lines and other comments between the comment and the code do not matter.
function spaced()
# First  # Bad

    # Second  # Good
    return nothing
end

# A comment after code is not on a line of its own.
x = 1  # Trailing comment, not reported
y = foo(1,  #= Trailing, not reported =#
    2)

# Every line of a comment between #= and =# is checked, empty lines are not.
function multiline()
    #= The first line of this comment is indented like the code
  but this line is not  # Bad
        and neither is this line  # Bad

    =#
    return nothing
end

# What looks like a comment, but is part of a string, is not reported.
text = """
# This is not a comment
      # and neither is this
"""

end # module IndentationLevelOfComments
    # Indented like the comment after end, not like the code  # Bad
