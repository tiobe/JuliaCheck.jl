module ModuleImportLocation

include("_common.jl")

using ...Properties: get_imported_pkg, haschildren, is_import, is_include, is_module,
    module_body

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "module-import-location"
Analysis.severity(::Check) = 9
Analysis.synopsis(::Check) = "Packages should be imported after the module keyword"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_module, n -> _check(this, ctxt, n))
    return nothing
end

"""
Whether the `import` or `using` in `node` only names modules that the statements `before` it
define, like `using .X` after `include("X.jl")` or after `module X ... end`. It cannot move
above that code.
"""
function _needs_earlier_code(node::SyntaxNode, before::Vector{SyntaxNode})::Bool
    defined = _defined_module.(before)
    return all(path -> _is_one_of(_local_module(path), defined), children(node))
end

function _is_one_of(name::Union{String, Nothing}, defined::Vector)::Bool
    return !isnothing(name) && name in defined
end

"""
The name of the module that the statement `node` defines: that of a `module`, or the name of
an included file, which is taken to define a module of the same name. `nothing` for any
other statement.
"""
function _defined_module(node::SyntaxNode)::Union{String, Nothing}
    if kind(node) == K"doc"
        node = last(children(node))
    end

    if is_module(node)
        return string(first(children(node)))
    end

    return is_include(node) ? get_imported_pkg(node) : nothing
end

"""
The `X` of a path `.X` or `.X.Y`, also when names are taken from it or it has an alias, as
in `.X: a` and `.X as Y`. `nothing` for any other path, like `X` or `..X`.
"""
function _local_module(path::SyntaxNode)::Union{String, Nothing}
    while kind(path) in KSet": as" && haschildren(path)
        path = first(children(path))
    end
    parts = string.(children(path))
    is_local = length(parts) >= 2 && parts[1] == "."
    return is_local && parts[2] != "." ? parts[2] : nothing
end

# Includes are skipped: they are followed by an import or a using (see `is_import`).
function _is_movable_import(node::SyntaxNode, before::Vector{SyntaxNode})::Bool
    if !is_import(node) || is_include(node)
        return false
    end
    return !_needs_earlier_code(node, before)
end

function _check(this::Check, ctxt::AnalysisContext, modjule::SyntaxNode)::Nothing
    mod_body = children(module_body(modjule))
    code_starts_here = findfirst(!is_import, mod_body)
    if ! isnothing(code_starts_here)
        for (i, node) in enumerate(mod_body)
            if i > code_starts_here && _is_movable_import(node, mod_body[1:i-1])
                report_violation(ctxt, this, node,
                    "Move imports to the top of the module, before any actual code"
                    )
            end
        end
    end
    return nothing
end

end # module ModuleImportLocation
