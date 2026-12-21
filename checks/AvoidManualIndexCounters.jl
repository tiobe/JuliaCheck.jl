module AvoidManualIndexCounters

using ...IterationHelpers: assigns_name, binding_names, incremented_name
using ...IterationHelpers: integer_assignment, is_enumerate_call, is_variable_read
using ...IterationHelpers: name_mentions
using JuliaSyntax: first_byte, last_byte, sourcetext
using ...Properties: get_iteration_parts, is_range
using ...SyntaxNodeHelpers: ancestors, find_descendants

include("_common.jl")

"The functions that give the indices of a collection, so that a loop over them has them."
const INDEX_FUNCTIONS = ("axes", "eachindex", "keys", "pairs")

"The result for a counter that does not start at 0 or at 1, or does not start at all."
const NO_START = -1

struct Check<:Analysis.Check end
Analysis.id(::Check) = "avoid-manual-index-counters"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Do not implement your own index counter"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"for", n -> _check(this, ctxt, n))
    return nothing
end

"""
Report the statement that increases a counter by one in each iteration of a `for` loop over
a collection, when the counter has the number of the element, so that `enumerate` gives it:

    index = 0
    for number in numbers
        index += 1
        println(index, number)
    end

Only a counter that is certainly the index is reported, as a counter that counts something
else, like the elements that pass a test, has no replacement in `enumerate`. See
`_is_index_counter` for what it takes.
"""
function _check(this::Check, ctxt::AnalysisContext, for_loop::SyntaxNode)::Nothing
    loop_variable, collection = get_iteration_parts(for_loop)
    if isnothing(loop_variable) || !_is_loop_over_collection(for_loop, collection)
        return nothing
    end
    body = last(children(for_loop))
    if kind(body) != K"block"
        return nothing
    end

    for statement in children(body)
        counter = incremented_name(statement)
        if !isnothing(counter) &&
                _is_index_counter(for_loop, body, statement, counter, loop_variable)
            report_violation(
                ctxt,
                this,
                statement,
                _message(counter, loop_variable, collection),
            )
        end
    end
    return nothing
end

"""
Whether `for_loop` has one iteration over a collection of which it does not have the
indices already: not a range, `eachindex(values)`, `enumerate(values)` and the like.
"""
function _is_loop_over_collection(for_loop::SyntaxNode, collection::SyntaxNode)::Bool
    has_one_iteration = numchildren(first(children(for_loop))) == 1
    return has_one_iteration && !(
        is_range(collection) || is_enumerate_call(collection) ||
        _is_call_of_index_function(collection)
    )
end

function _is_call_of_index_function(node::SyntaxNode)::Bool
    if kind(node) != K"call" || numchildren(node) < 2
        return false
    end
    callee = strip(sourcetext(first(children(node))))
    return last(split(callee, ".")) in INDEX_FUNCTIONS
end

"""
Whether the statement `increment` of the body of `for_loop` counts the iterations, so that
the counter is always the index that `enumerate` gives. This is so when:

- The counter is set to 0 or to 1 by a statement just before the loop, in the same block,
  with no other use of the counter in between.
- That is the only assignment to the counter in the loop, and it is a statement of the body
  and not nested in an `if` or any other construct, so it is done in every iteration, and
  no `continue` before it can skip it.
- The counter starts at 0 and all of its uses are after the increase, or it starts at 1 and
  they are all before it, so that it has the number of the iteration in the body. A counter
  that has the number minus one, or plus one, is not the index that `enumerate` gives.
- The body reads the counter, and reads the variable of the loop, so that `enumerate` has
  two parts to give.
- The counter is not used after the loop, where there is no replacement for its last value.
"""
function _is_index_counter(
    for_loop::SyntaxNode,
    body::SyntaxNode,
    increment::SyntaxNode,
    counter::Symbol,
    loop_variable::SyntaxNode,
)::Bool
    start = _start_of_counter(for_loop, counter)
    if start == NO_START || _is_assigned_elsewhere(body, increment, counter)
        return false
    end

    if _is_skipped_by_continue(for_loop, body, increment)
        return false
    end

    mentions = name_mentions(counter, body, increment)
    if !any(is_variable_read, mentions) || !_is_in_order(mentions, increment, start)
        return false
    end
    return _reads_loop_variable(body, loop_variable, counter) &&
        !_is_used_after(for_loop, counter)
end

"""
The value, 0 or 1, that the statements before `for_loop` set `counter` to, or `NO_START`.
The nearest assignment to the counter has to be `counter = 0` or `counter = 1`, and the
statements after it, up to the loop, do not mention the counter.
"""
function _start_of_counter(for_loop::SyntaxNode, counter::Symbol)::Int
    block = for_loop.parent
    if isnothing(block) || !(kind(block) in KSet"block toplevel")
        return NO_START
    end
    statements = children(block)
    position = findfirst(statement -> statement === for_loop, statements)
    if isnothing(position)
        return NO_START
    end

    for statement in Iterators.reverse(statements[1:position-1])
        assignment = integer_assignment(statement)
        if !isnothing(assignment) && first(assignment) == counter
            value = last(assignment)
            return value in (0, 1) ? value : NO_START
        elseif !isempty(name_mentions(counter, statement))
            return NO_START
        end
    end
    return NO_START
end

"Whether the counter is assigned in `body` other than by `increment`, in any depth."
function _is_assigned_elsewhere(
    body::SyntaxNode,
    increment::SyntaxNode,
    counter::Symbol,
)::Bool
    assignments = find_descendants(n -> assigns_name(n, counter), body)
    return length(assignments) != 1 || first(assignments) !== increment
end

"""
Whether a `continue` of `for_loop` is before `increment`, which then is not done in each
iteration.

A `continue` that is in a loop inside `for_loop` is not one of them: it ends an iteration
of that loop, and the increase that comes after that loop is still done.
"""
function _is_skipped_by_continue(
    for_loop::SyntaxNode,
    body::SyntaxNode,
    increment::SyntaxNode,
)::Bool
    continues = find_descendants(n -> kind(n) == K"continue", body)
    return any(continues) do node
        first_byte(node) < first_byte(increment) && _is_in_loop(node, for_loop)
    end
end

"""
Whether the innermost `for` or `while` loop around `node` is `for_loop`. If `node` is in no
loop, which does not happen for a `continue` that is in the body of `for_loop`, the answer
is yes: the counter is then not reported, which is the safe side.
"""
function _is_in_loop(node::SyntaxNode, for_loop::SyntaxNode)::Bool
    enclosing = ancestors(node)
    position = findfirst(n -> kind(n) in KSet"for while", enclosing)
    return isnothing(position) || enclosing[position] === for_loop
end

"""
Whether all the `mentions` of a counter that starts at `start` are after the `increment`
if it starts at 0, and all before it if it starts at 1.
"""
function _is_in_order(
    mentions::Vector{SyntaxNode},
    increment::SyntaxNode,
    start::Int,
)::Bool
    if start == 0
        return all(mention -> first_byte(mention) > last_byte(increment), mentions)
    end
    return all(mention -> last_byte(mention) < first_byte(increment), mentions)
end

"Whether the body reads one of the variables of the loop, and the loop has no such name."
function _reads_loop_variable(
    body::SyntaxNode,
    loop_variable::SyntaxNode,
    counter::Symbol,
)::Bool
    names = binding_names(loop_variable)
    is_read(name) = any(is_variable_read, name_mentions(name, body))
    return !(counter in names) && any(is_read, names)
end

"""
Whether the counter is used after `for_loop`, in the statements that follow it in the block,
until the one that sets it again without using its old value.
"""
function _is_used_after(for_loop::SyntaxNode, counter::Symbol)::Bool
    statements = children(for_loop.parent)
    position = findfirst(statement -> statement === for_loop, statements)
    if isnothing(position)
        return true
    end

    for statement in statements[position+1:end]
        if _is_set_again(statement, counter)
            return false
        elseif !isempty(name_mentions(counter, statement))
            return true
        end
    end
    return false
end

"Whether `statement` is `counter = value`, where the value does not use the counter."
function _is_set_again(statement::SyntaxNode, counter::Symbol)::Bool
    if kind(statement) != K"=" || numchildren(statement) != 2
        return false
    end
    target, value = children(statement)
    return kind(target) == K"Identifier" && target.val == counter &&
        isempty(name_mentions(counter, value))
end

function _message(
    counter::Symbol,
    loop_variable::SyntaxNode,
    collection::SyntaxNode,
)::String
    loop_text = strip(sourcetext(loop_variable))
    collection_text = strip(sourcetext(collection))
    return "'$counter' counts the iterations by hand: iterate with " *
        "'for ($counter, $loop_text) in enumerate($collection_text)' and remove the counter"
end

end # module AvoidManualIndexCounters
