# Outside any module the file level is global scope as well.
global FILE_LEVEL = 1  # Bad

module NoGlobalKeywordInGlobalScope

# The examples of the rule.
global MY_GLOBAL_VAR::Int64 = 42  # Bad
global const MY_GLOBAL_CONST = 84  # Bad
MY_GOOD_VAR::Int64 = 42
const MY_GOOD_CONST = 84

# Other forms of the keyword in global scope.
const global CONST_FIRST = 1  # Bad
global DECLARED_ONLY  # Bad
global ONE, TWO = 1, 2  # Bad
global UNTYPED = 1  # Bad
"A docstring does not change the scope."
global DOCUMENTED = 1  # Bad

# The constructs `begin` and `if` do not open a scope.
begin
    global IN_BEGIN = 1  # Bad
end
if true
    global IN_IF = 1  # Bad
elseif false
    global IN_ELSEIF = 2  # Bad
else
    global IN_ELSE = 3  # Bad
end

# Boolean expressions and the ternary operator do not open a scope either.
true && (global IN_AND = 1)  # Bad
false || (global IN_OR = 1)  # Bad
true ? (global IN_TERNARY = 1) : 2  # Bad

# These open a local scope, where `global` is needed to assign to a global variable.
for i in 1:2
    global IN_FOR = i  # Good
end
while false
    global IN_WHILE = 1  # Good
end
let
    global IN_LET = 1  # Good
end
try
    global IN_TRY = 1  # Good
catch
    global IN_CATCH = 2  # Good
finally
    global IN_FINALLY = 3  # Good
end
foreach(1:2) do i
    global IN_DO = i  # Good
end
@testset "Many macros wrap their body in a scope" begin
    global IN_MACRO_CALL = 1  # Good
end
set_lambda = () -> (global IN_LAMBDA = 1)  # Good
in_lambda_and = () -> true && (global IN_LAMBDA_AND = 1)  # Good

function in_function()::Nothing
    global IN_FUNCTION = 1  # Good
    return nothing
end
short_form() = (global IN_SHORT_FORM = 1)  # Good
function in_function_and()::Nothing
    true && (global IN_FUNCTION_AND = 1)  # Good
    return nothing
end
macro in_macro()
    global IN_MACRO = 1  # Good
end

# Quoted code is not executed here.
expression = quote
    global IN_QUOTE = 1  # Good
end

# A nested module has its own global scope.
module Nested
global IN_NESTED = 1  # Bad
function in_nested_function()::Nothing
    global IN_NESTED_FUNCTION = 1  # Good
    return nothing
end
end # module Nested

# So does a bare module.
baremodule Bare
global IN_BARE = 1  # Bad
function in_bare_function()::Nothing
    global IN_BARE_FUNCTION = 1  # Good
    return nothing
end
end # module Bare

end # module NoGlobalKeywordInGlobalScope
