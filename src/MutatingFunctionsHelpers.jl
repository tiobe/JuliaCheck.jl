module MutatingFunctionsHelpers

export get_mutated_variables_in_scope

using JuliaSyntax: SyntaxNode, children, is_leaf, kind, @KSet_str, @K_str
using ..Properties: get_call_name_from_call_node, is_array_assignment, is_broadcasting_assignment,
    is_call, is_field_assignment, is_operator, is_quoted_code

"""Returns a set of all variables that are mutated within a given scope.

Finds this out by walking through the function, and picking out all assignments and calls
that mutate a variable. The walk does not go into quoted code, which does not run here. Currently, this list is:
* assignments to an array element      (eg. x[1] = 1)
* mutating function calls              (eg. push!(x, 1)), of the argument that they
  overwrite: the first one, but the second one for `lmul!(a, x)` and `ldiv!(a, x)`
* broadcasting assignments to an array (eg. x .= 1)
* field assignments on a type          (eg. x.field = 1)
"""
function get_mutated_variables_in_scope(scope_node::SyntaxNode)::Set{String}
    all_mutated_variables = Set{String}()
    function visit(n::SyntaxNode)::Nothing
        argument = _overwritten_argument(n)
        if !isnothing(argument)
            push!(all_mutated_variables, string(argument))
        elseif is_array_assignment(n)
            mutated_var = string(first(children(n)))
            push!(all_mutated_variables, mutated_var)
        elseif is_broadcasting_assignment(n)
            mutated_var = string(first(children(n)))
            push!(all_mutated_variables, mutated_var)
        elseif is_field_assignment(n)
            field_assignment = first(children(n))
            mutated_var = string(first(children(field_assignment)))
            push!(all_mutated_variables, mutated_var)
        end
        if !is_leaf(n) && !is_quoted_code(n)
            foreach(visit, children(n))
        end
        return nothing
    end
    visit(scope_node)
    return all_mutated_variables
end

"""
The argument that `node`, a call of a function whose name ends with `!`, overwrites, if it is
a plain name. It is `nothing` if it is not, and for any other node.
"""
function _overwritten_argument(node::SyntaxNode)::Union{SyntaxNode, Nothing}
    if !is_call(node) || is_operator(node)
        return nothing
    end
    name = get_call_name_from_call_node(node)
    # The first child is the name of the function, so the first argument is the second child.
    index = _overwrites_second_argument(name, node) ? 3 : 2
    if !endswith(name, "!") || length(children(node)) < index
        return nothing
    end
    argument = children(node)[index]
    return kind(argument) == K"Identifier" ? argument : nothing
end

"""
Whether the call `node` of the function `name` overwrites its second argument: `lmul!(A, B)`
and `ldiv!(A, B)` put the result in `B`. `rmul!` and `rdiv!` overwrite their first argument,
and so does `ldiv!(Y, A, B)`, with three arguments.
"""
function _overwrites_second_argument(name::String, node::SyntaxNode)::Bool
    if name == "ldiv!"
        arguments = view(children(node), 2:length(children(node)))
        return count(argument -> !(kind(argument) in KSet"parameters ="), arguments) == 2
    end
    return name == "lmul!"
end

end # module MutatingFunctionsHelpers
