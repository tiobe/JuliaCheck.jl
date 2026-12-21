module DoNotChangeNonContainerConsts

using ...GlobalVariableHelpers: is_global_constant
using ...Properties: inside, is_root_node
using ...RedefinitionHelpers: are_alternatives, constant_names, module_identity
using ...SyntaxNodeHelpers: find_descendants

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "do-not-change-non-container-consts"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Do not change non-container constants"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report each constant of the file that is defined again in the same module, and each constant
that a loop defines again at every iteration. The `const` statements come in the order of
the source, so those that are in `definitions` come before the current one.
"""
function _check(this::Check, ctxt::AnalysisContext, root::SyntaxNode)::Nothing
    definitions = Dict{Tuple{Int, String}, Vector{SyntaxNode}}()
    for const_node in find_descendants(is_global_constant, root)
        for name in constant_names(const_node)
            key = (module_identity(const_node), string(name))
            earlier = get!(definitions, key, SyntaxNode[])
            index = findfirst(node -> !are_alternatives(node, const_node), earlier)
            if !isnothing(index)
                line, _ = source_location(earlier[index])
                report_violation(
                    ctxt, this, name, "Constant '$name' is already defined at line $line."
                )
            end

            if inside(const_node, _is_loop)
                report_violation(
                    ctxt, this, name,
                    "Constant '$name' is defined again at every iteration of the loop."
                )
            end
            push!(earlier, const_node)
        end
    end
    return nothing
end

"Whether `node` is a `for` or `while` loop."
_is_loop(node::SyntaxNode)::Bool = kind(node) in KSet"for while"

end # module DoNotChangeNonContainerConsts
