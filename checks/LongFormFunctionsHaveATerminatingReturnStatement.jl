module LongFormFunctionsHaveATerminatingReturnStatement

include("_common.jl")

using ...Properties: inside, is_struct, get_func_name, get_func_body, get_macro_name, haschildren
using ...WhitespaceHelpers: normalized_green_child_range

"Macros that run their argument as a task, where a `return` does not leave the function."
const TASK_MACROS = Set(["@async", "@spawn", "@spawnat"])

"Functions that never return, as they throw an exception."
const THROWING_FUNCTIONS = Set(["throw", "error", "rethrow"])

struct Check <: Analysis.Check end
Analysis.id(::Check) = "long-form-functions-have-a-terminating-return-statement"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) =
    "Long form functions should end with an explicit return statement"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"function", node -> begin
        body = get_func_body(node)
        if ! isnothing(body)
            _check(this, ctxt, body)
        end
    end)
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, func_body::SyntaxNode)::Nothing
    @assert kind(func_body.parent) == K"function" "Expected the body of a [function], got $(kind(func_body))"
    fname = get_func_name(func_body.parent)
    if isnothing(fname) fname = "<invalid>" end
    if kind(func_body) != K"block" || inside(func_body, is_struct)
        # It is either a short-form function or an inner constructor.
        return
    end
    if !_ends_with_return(func_body)
        parent = func_body.parent
        green_children = children(parent.raw)
        end_range = normalized_green_child_range(parent, lastindex(green_children))
        report_violation(ctxt, this, end_range, synopsis(this))
    end
    return nothing
end

"""
Whether every way through `node`, the last statement of a function, ends in a `return` or
in throwing an exception.
"""
function _ends_with_return(node::SyntaxNode)::Bool
    if kind(node) == K"block"
        # An empty block is odd, but happens. It should contain "return nothing".
        return haschildren(node) && _ends_with_return(children(node)[end])
    elseif kind(node) ∈ KSet"if elseif ?"
        # A 2-child [if]/[elseif] has no [else] branch, so it can fall through without returning.
        if numchildren(node) < 3
            return false
        end
        # The first child is the condition; the rest are the branches.
        return all(_ends_with_return, children(node)[2:end])
    elseif kind(node) == K"macrocall" && get_macro_name(node) in TASK_MACROS
        return false
    elseif kind(node) ∈ KSet"let macrocall parens"
        # The body of a `let` and the argument of a macro, as in `@inbounds return x`.
        return haschildren(node) && _ends_with_return(children(node)[end])
    elseif kind(node) == K"try"
        return _try_ends_with_return(node)
    elseif kind(node) == K"while"
        return _is_endless_loop_that_returns(node)
    elseif kind(node) == K"call"
        return _is_throwing_call(node)
    else
        return kind(node) == K"return"
    end
end

"Whether `node` calls `throw`, `error` or `rethrow`, qualified with `Base` or `Core` or not."
function _is_throwing_call(node::SyntaxNode)::Bool
    callee = first(children(node))
    if kind(callee) == K"." && string(first(children(callee))) in ("Base", "Core")
        callee = last(children(callee))
    end
    return kind(callee) == K"Identifier" && string(callee) in THROWING_FUNCTIONS
end

"""
Whether a `try` statement ends in a `return`: its `finally` block does, or both the way
without an exception, through the `try` block and the `else` block, and the `catch` block do.
"""
function _try_ends_with_return(node::SyntaxNode)::Bool
    body_returns = _ends_with_return(first(children(node)))
    catch_returns = true # Without a `catch` block, the exception goes on to the caller
    for clause in children(node)[2:end]
        clause_returns = _ends_with_return(last(children(clause)))
        if kind(clause) == K"finally" && clause_returns
            return true
        elseif kind(clause) == K"catch"
            catch_returns = clause_returns
        elseif kind(clause) == K"else"
            body_returns = body_returns || clause_returns
        end
    end
    return body_returns && catch_returns
end

"""
Whether `node` is a `while true` loop that is only left through a `return`: it has one, and it
has no `break`.
"""
function _is_endless_loop_that_returns(node::SyntaxNode)::Bool
    condition, body = children(node)
    return string(condition) == "true" && _contains_return(body) && !_contains_break(body)
end

function _contains_return(node::SyntaxNode)::Bool
    if kind(node) == K"return"
        return true
    end
    # A `return` in a function inside the loop does not leave the loop.
    return !(kind(node) ∈ KSet"function -> do macro") &&
        any(_contains_return, something(node.children, SyntaxNode[]))
end

"Whether `node` has a `break` for the loop it is the body of, and not for a loop inside."
function _contains_break(node::SyntaxNode)::Bool
    if kind(node) == K"break"
        return true
    end
    return !(kind(node) ∈ KSet"for while function -> do macro") &&
        any(_contains_break, something(node.children, SyntaxNode[]))
end

end # module LongFormFunctionsHaveATerminatingReturnStatement
