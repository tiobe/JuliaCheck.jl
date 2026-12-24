module GlobalNonConstVariablesShouldHaveTypeAnnotations

using JuliaSyntax: sourcetext

using ...Properties: is_constant, is_global_decl, haschildren, is_mod_toplevel
include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "global-non-const-variables-should-have-type-annotations"
Analysis.severity(::Check) = 6
Analysis.synopsis(::Check) = "Global non-const variables should have type annotations"

function _is_module_level_global(node::SyntaxNode)::Bool
    if !is_global_decl(node) || is_constant(node)
        return false
    end

    return !isnothing(node.parent) && is_mod_toplevel(node.parent)
end

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, _is_module_level_global, node -> begin
        _check(this, ctxt, node)
    end)
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, glob_var::SyntaxNode)::Nothing
    if !haschildren(glob_var)
        @debug "Global declaration has no children, skipping check." glob_var
        return nothing
    end
    declarations = kind(glob_var) == K"global" ? children(glob_var) : [glob_var]
    for target in mapreduce(_targets, vcat, declarations; init=SyntaxNode[])
        for name in _names_without_type(target)
            report_violation(ctxt, this, name,
                "Global non-const variable '$(sourcetext(name))' does not have a type " *
                "annotation."
                )
        end
    end
    return nothing
end

"""
What `declaration` declares: the left-hand side of an assignment, and of each assignment
that is chained to it, as in `a = b = 1`. A name without a value, like in `global a`, is
itself the target.
"""
function _targets(declaration::SyntaxNode)::Vector{SyntaxNode}
    if !(kind(declaration) in KSet"= op=")
        return [declaration]
    end
    target, value = first(children(declaration)), last(children(declaration))
    return kind(value) == K"=" ? [target; _targets(value)] : [target]
end

"""
The names in `target`, the left-hand side of a declaration, that have no type annotation. In
`a, b::Int = 1, 2` it is `a`. A field and an element, like `x.a` and `x[1]`, declare no
global.
"""
function _names_without_type(target::SyntaxNode)::Vector{SyntaxNode}
    if kind(target) in KSet":: . ref"
        return SyntaxNode[]
    elseif kind(target) in KSet"tuple parameters ..."
        return mapreduce(_names_without_type, vcat, children(target); init=SyntaxNode[])
    end
    return [target]
end

end # module GlobalNonConstVariablesShouldHaveTypeAnnotations
