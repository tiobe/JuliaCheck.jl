module RedefinitionHelpers

using ..GlobalVariableHelpers: assigned_identifiers
using JuliaSyntax: SyntaxNode, children, first_byte, kind, @K_str, @KSet_str
using ..Properties: haschildren, is_module
using ..SyntaxNodeHelpers: ancestors

export are_alternatives
export constant_names
export module_identity

"The identity of the module of `node`: where it starts, or 0 for the file itself."
function module_identity(node::SyntaxNode)::Int
    modules = filter(is_module, ancestors(node))
    return isempty(modules) ? 0 : first_byte(first(modules))
end

"Whether `node` is a branch of an `if`: its body, or the `elseif` or `else` after it."
function _is_branch(node::SyntaxNode)::Bool
    return !isnothing(node.parent) && kind(node.parent) in KSet"if elseif"
end

"""
Whether only one of the two nodes can run, as they are in different branches of an `if`,
like `if Sys.iswindows() ... else ... end`. That is a way to choose a definition, and not
to change it.
"""
function are_alternatives(earlier_node::SyntaxNode, later_node::SyntaxNode)::Bool
    later_chain = ancestors(later_node; include_self=true)
    is_in_later(node::SyntaxNode) = any(other -> other === node, later_chain)
    for branch in filter(_is_branch, ancestors(earlier_node; include_self=true))
        if is_in_later(branch.parent) && !is_in_later(branch)
            return true
        end
    end
    return false
end

"""
The identifiers that the `const` node `node` gives a value to, in source order: `A` in
`const A = 1`, `const A::Int = 1`, `const global A = 1` and `global const A = 1`, and each
name in `const A, B = 1, 2`.

A name that is computed, `const \$name = 1`, is not an identifier, so it is not included.
Nor is the `const` of a field of a struct, `const bits::Vector{UInt64}`, which has no value.
"""
function constant_names(node::SyntaxNode)::Vector{SyntaxNode}
    names = SyntaxNode[]
    if kind(node) != K"const" || !haschildren(node)
        return names
    end

    for child in children(node)
        _add_constant_names!(names, child)
    end
    return names
end

"Add the names of the assignment in `node`, which is it, or the `global` that has it."
function _add_constant_names!(names::Vector{SyntaxNode}, node::SyntaxNode)::Nothing
    if kind(node) == K"=" && haschildren(node)
        left_side = first(children(node))
        append!(names, assigned_identifiers(left_side))
    elseif kind(node) == K"global" && haschildren(node)
        for child in children(node)
            _add_constant_names!(names, child)
        end
    end
    return nothing
end

end # module RedefinitionHelpers
