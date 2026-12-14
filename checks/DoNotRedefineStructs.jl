module DoNotRedefineStructs

using JuliaSyntax: first_byte
using ...Properties: get_struct_name, is_module, is_root_node
using ...SyntaxNodeHelpers: ancestors, find_descendants

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "do-not-redefine-structs"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Do not redefine structs"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report each struct of the file that is defined again in the same module. The structs come
in the order of the source, so those that are in `definitions` come before the current one.
"""
function _check(this::Check, ctxt::AnalysisContext, root::SyntaxNode)::Nothing
    definitions = Dict{Tuple{Int, String}, Vector{SyntaxNode}}()
    for struct_node in find_descendants(_is_defined_here, root)
        name = get_struct_name(struct_node)
        if isnothing(name) || _is_interpolated(name)
            continue
        end

        key = (_module_id(struct_node), string(name))
        earlier = get(definitions, key, SyntaxNode[])
        index = findfirst(node -> !_are_alternatives(node, struct_node), earlier)
        if !isnothing(index)
            line, _ = source_location(earlier[index])
            report_violation(
                ctxt, this, name, "Struct '$name' is already defined at line $line"
            )
        end
        definitions[key] = vcat(earlier, struct_node)
    end
    return nothing
end

"Whether `node` is part of an interpolation, as in `struct \$T`: its name is not known yet."
function _is_interpolated(node::SyntaxNode)::Bool
    return any(a -> kind(a) == K"$", ancestors(node; include_self=true))
end

"Whether `node` is a struct that the file defines: a struct in quoted code is not."
function _is_defined_here(node::SyntaxNode)::Bool
    return kind(node) == K"struct" && !any(a -> kind(a) == K"quote", ancestors(node))
end

"The identity of the module of `node`: where it starts, or 0 for the file itself."
function _module_id(node::SyntaxNode)::Int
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
function _are_alternatives(earlier_node::SyntaxNode, later_node::SyntaxNode)::Bool
    later_chain = ancestors(later_node; include_self=true)
    is_in_later(node::SyntaxNode) = any(other -> other === node, later_chain)
    for branch in filter(_is_branch, ancestors(earlier_node; include_self=true))
        if is_in_later(branch.parent) && !is_in_later(branch)
            return true
        end
    end
    return false
end

end # module DoNotRedefineStructs
