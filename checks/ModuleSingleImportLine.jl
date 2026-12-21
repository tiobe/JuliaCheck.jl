module ModuleSingleImportLine

include("_common.jl")
using ...OrderingHelpers: first_out_of_order
using ...Properties: get_imported_pkg, is_import, is_include, is_module

struct Check<:Analysis.Check end
Analysis.id(::Check) = "module-single-import-line"
Analysis.severity(::Check) = 9

"The synopsis of the rule."
const SYNOPSIS = "The list of packages should be in alphabetical order"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_module, n -> _check(this, ctxt, n))
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, module_node::SyntaxNode)::Nothing
    @assert kind(module_node) == K"module" "Expected a [module] node, got [$(kind(module_node))]."
    @assert numchildren(module_node) == 2 "This module has a weird shape: " * string(module_node)
    @assert kind(children(module_node)[2]) == K"block" "The second child of a [module] node is not a [block]!"

    # Filters on using, import, include.
    imports = filter(is_import, children(children(module_node)[2]))

    _check_multiple_imports_on_line(this, ctxt, imports)

    # Check imports/usings
    _check_ordering(this, ctxt, imports, node -> !is_include(node) && numchildren(node) <= 1)

    # Check includes
    _check_ordering(this, ctxt, imports, is_include)
    return nothing
end

function _check_multiple_imports_on_line(this::Check, ctxt::AnalysisContext, imports::Vector{SyntaxNode})::Nothing
    for node in filter(!is_include, imports)
        if numchildren(node) > 1
            report_violation(ctxt, this, node, "Import only one package per line.")
        end
    end
    return nothing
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
        report_violation(ctxt, this, nodes[first_unordered], SYNOPSIS)
    end
    return nothing
end

end # module ModuleSingleImportLine
