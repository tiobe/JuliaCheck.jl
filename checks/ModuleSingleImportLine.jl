module ModuleSingleImportLine

using ...OrderingHelpers: first_out_of_order
using ...Properties: get_imported_pkg, is_import, is_include, is_module, module_body

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "module-single-import-line"
Analysis.severity(::Check) = 9
Analysis.synopsis(::Check) = "The list of packages should be in alphabetical order"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_module, n -> _check(this, ctxt, n))
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, module_node::SyntaxNode)::Nothing
    # Filters on using, import, include.
    imports = filter(is_import, children(module_body(module_node)))

    _check_multiple_imports_on_line(this, ctxt, imports)

    # Check imports/usings. A module that is defined inside this one, like `.X`, cannot be
    # imported before its definition, so these have an order of their own.
    single = filter(node -> !is_include(node) && numchildren(node) <= 1, imports)
    _check_ordering(this, ctxt, single, !_is_submodule_import)
    _check_ordering(this, ctxt, single, _is_submodule_import)

    # Check includes
    _check_ordering(this, ctxt, imports, is_include)
    return nothing
end

function _check_multiple_imports_on_line(
    this::Check, ctxt::AnalysisContext, imports::Vector{SyntaxNode}
)::Nothing
    for node in filter(!is_include, imports)
        if numchildren(node) > 1
            report_violation(ctxt, this, node, "Import only one package per line.")
        end
    end
    return nothing
end

"Whether `node` imports from inside its module: its path starts with one dot, like `.X`."
function _is_submodule_import(node::SyntaxNode)::Bool
    path = first(children(node))
    # `using .X: a` and `import .X as Y` have the path one level down.
    while kind(path) in KSet": as"
        path = first(children(path))
    end

    # One dot and then a name: `..X` is outside this module.
    dots = map(part -> kind(part) == K".", children(path))
    return findfirst(!, dots) == 2
end

function _check_ordering(
    this::Check,
    ctxt::AnalysisContext,
    imports::Vector{SyntaxNode},
    predicate::Function
)::Nothing
    nodes = filter(predicate, imports)
    first_unordered = first_out_of_order(get_imported_pkg(node) for node in nodes)
    if !isnothing(first_unordered)
        report_violation(ctxt, this, nodes[first_unordered], synopsis(this))
    end
    return nothing
end

end # module ModuleSingleImportLine
