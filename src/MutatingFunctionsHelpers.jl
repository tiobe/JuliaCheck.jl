module MutatingFunctionsHelpers

export get_mutated_variables_in_scope, overwrites_second_argument

using JuliaSyntax: SyntaxNode, children, is_leaf, kind, @KSet_str, @K_str
using ..Properties: is_array_assignment,
    is_broadcasting_assignment, is_call, is_field_assignment, is_operator, is_quoted_code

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
The argument that `node`, a call of a function with a name that ends in `!`, overwrites, if
it is a plain name. It is `nothing` if it is not, and for any other node.
"""
function _overwritten_argument(node::SyntaxNode)::Union{SyntaxNode, Nothing}
    if !is_call(node) || is_operator(node)
        return nothing
    end
    # The `!` functions of BLAS and LAPACK often take flags first, like `tA` or `uplo`, so
    # which argument they overwrite cannot be told from the call.
    if _module_name(node) in ("BLAS", "LAPACK")
        return nothing
    end

    name = _last_name(first(children(node)))
    # `Base.:!(x)` is a call of the operator `!`, which changes nothing.
    if name == "!" || !endswith(name, "!")
        return nothing
    end

    arguments = view(children(node), 2:length(children(node)))
    positional = count(argument -> !(kind(argument) in KSet"parameters ="), arguments)
    # The first child is the name of the function, so argument n is child n + 1.
    index = overwrites_second_argument(name, positional) ? 3 : 2
    if length(children(node)) < index
        return nothing
    end
    argument = children(node)[index]
    return kind(argument) == K"Identifier" ? argument : nothing
end

"The last part of a name: `push!` of `push!` and of `Base.push!`, `BLAS` of `A.BLAS`."
function _last_name(name::SyntaxNode)::String
    while kind(name) in KSet". quote parens" && !is_leaf(name)
        name = last(children(name))
    end
    return string(name)
end

"The module that the call `node` names, like `BLAS` for `BLAS.scal!(x)`, or `nothing`."
function _module_name(node::SyntaxNode)::Union{String, Nothing}
    callee = first(children(node))
    if kind(callee) != K"."
        return nothing
    end
    return _last_name(first(children(callee)))
end

"""
Whether the function `name`, with `positional` positional arguments, overwrites the second
one: `lmul!(A, B)` and `ldiv!(A, B)` put the result in `B`. `rmul!` and `rdiv!` overwrite
their first argument, and so does `ldiv!(Y, A, B)`, with three arguments.
"""
function overwrites_second_argument(name::AbstractString, positional::Int)::Bool
    return positional == 2 && name in ("lmul!", "ldiv!")
end

end # module MutatingFunctionsHelpers
