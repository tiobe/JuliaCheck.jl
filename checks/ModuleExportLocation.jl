module ModuleExportLocation

include("_common.jl")

using ...Properties: is_export, is_import, is_module, module_body

struct Check <: Analysis.Check end
Analysis.id(::Check) = "module-export-location"
Analysis.severity(::Check) = 9
Analysis.synopsis(::Check) = "Exports should be implemented after the include instructions"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_module, n -> _check(this, ctxt, n))
    return nothing
end

_no_ex_imports(node::SyntaxNode) = ! (is_import(node) || is_export(node))

function _check(this::Check, ctxt::AnalysisContext, modjule::SyntaxNode)::Nothing
    mod_body = children(module_body(modjule))
    last_export = findlast(is_export, mod_body)
    if isnothing(last_export) return nothing end

    code_begin = findfirst(_no_ex_imports, mod_body)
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
