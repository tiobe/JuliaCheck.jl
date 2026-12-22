module RedefinitionHelpers

using ..GlobalVariableHelpers: assigned_identifiers, constant_assignments
using JuliaSyntax: SyntaxNode, children, first_byte, kind, @KSet_str
using ..Properties: is_module
using ..SyntaxNodeHelpers: ancestors, enclosing_module

export are_alternatives
export constant_names
export module_identity

"The identity of the module of `node`: where it starts, or 0 for the file itself."
function module_identity(node::SyntaxNode)::Int
    around = enclosing_module(node)
    # `node` itself is the answer when it is the root, which is not a module around it.
    return around !== node && is_module(around) ? first_byte(around) : 0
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
    for assignment in constant_assignments(node)
        left_side = first(children(assignment))
        append!(names, assigned_identifiers(left_side))
    end
    return names
end

end # module RedefinitionHelpers
