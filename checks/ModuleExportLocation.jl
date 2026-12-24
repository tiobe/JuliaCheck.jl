module ModuleExportLocation

using ...Properties: is_export, is_import, is_module, is_public,
    module_body

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "module-export-location"
Analysis.severity(::Check) = 9
Analysis.synopsis(::Check) = "Exports should be implemented after the include instructions"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_module, n -> _check(this, ctxt, n))
    return nothing
end

# Not an import, nor a statement of the public interface of the module.
_is_interface(node::SyntaxNode)::Bool = is_export(node) || is_public(node)
_is_code(node::SyntaxNode)::Bool = !(is_import(node) || _is_interface(node))

function _check(this::Check, ctxt::AnalysisContext, modjule::SyntaxNode)::Nothing
    mod_body = children(module_body(modjule))
    code_begin = findfirst(_is_code, mod_body)
    if isnothing(code_begin)
        # Nothing to check that is not yet covered by other rules.
        return nothing
    end

    for node in filter(is_export, mod_body[code_begin:end])
        report_violation(ctxt, this, node, synopsis(this))
    end
    return nothing
end

end # module ModuleExportLocation
