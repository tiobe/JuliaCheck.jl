module DoNotRedefineStructs

using ...Properties: get_struct_name, inside, is_interpolated, is_root_node
using ...RedefinitionHelpers: are_alternatives, module_identity
using ...SyntaxNodeHelpers: find_descendants

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "do-not-redefine-structs"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Do not redefine structs"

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
        if isnothing(name) || is_interpolated(name)
            continue
        end

        key = (module_identity(struct_node), string(name))
        earlier = get!(definitions, key, SyntaxNode[])
        index = findfirst(node -> !are_alternatives(node, struct_node), earlier)
        if !isnothing(index)
            line, _ = source_location(earlier[index])
            report_violation(
                ctxt, this, name, "Struct '$name' is already defined at line $line"
            )
        end
        push!(earlier, struct_node)
    end
    return nothing
end

"Whether `node` is a struct that the file defines: a struct in quoted code is not."
function _is_defined_here(node::SyntaxNode)::Bool
    return kind(node) == K"struct" && !inside(node, n -> kind(n) == K"quote")
end

end # module DoNotRedefineStructs
