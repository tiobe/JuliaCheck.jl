module SingleModuleFile

using JuliaSyntax: filename, sourcetext
using ...Properties: get_module_name, is_module

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "single-module-file"
Analysis.severity(::Check) = 5
Analysis.synopsis(::Check) = "Single module per file"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_module, node -> _check(this, ctxt, node))
    return nothing
end

# Julia names its files in lowercase, like `precompilation.jl` for `Precompilation`.
function _matches_file_name(mod_name::String, file_name::AbstractString)::Bool
    return file_name == mod_name || file_name == lowercase(mod_name)
end

# A computed name is not known, so the code that gives it is shown.
function _name_to_show(module_node::SyntaxNode)::String
    id_node, name = get_module_name(module_node)
    return something(name, sourcetext(id_node))
end

function _check(this::Check, ctxt::AnalysisContext, module_node::SyntaxNode)::Nothing
    father = module_node.parent
    kids = children(father)
    if kind(father) == K"toplevel"
        mod_id, mod_name = get_module_name(module_node)
        file_name = basename(filename(module_node))[1:end-3]
        if !isnothing(mod_name) && !_matches_file_name(mod_name, file_name)
            report_violation(ctxt, this, mod_id,
                    "Module name $mod_name should match its file name: $file_name."
                    )
        end

        if length(kids) > 1
            # This is not a submodule, and it has got siblings, which is bad, since
            # the top-level module should contain the whole of the file's contents.
            modules = filter(is_module, kids)
            if module_node !== modules[1]
                # Everything else below has already been reported
                return nothing
            end
            name_1st_mod = _name_to_show(modules[1])
            for node in modules[2:end]  # all modules but the 1st
                mod_id = first(children(node))
                mod_name = _name_to_show(node)
                report_violation(ctxt, this, mod_id,
                        "Module '$mod_name' should be inside '$name_1st_mod' " *
                        "or in its own file."
                        )
            end
        end
    end
    return nothing
end

end # module SingleModuleFile
