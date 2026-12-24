module UnderscorePrefixForPrivateFunctions

using ...FunctionNameHelpers: imported_names, is_outer_constructor
using ...Properties: get_func_name, is_export, is_function, is_module, is_public,
    is_qualified_name,
    module_body

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "underscore-prefix-for-private-functions"
Analysis.severity(::Check) = 8
Analysis.synopsis(::Check) =
    "Private functions are prefixed with one underscore _ character"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_module, n -> _check(this, ctxt, n))
    return nothing
end

"""
Whether the function at `name_node` has a name that cannot be given an underscore: that of a
method of a function of another module, qualified or imported, of a constructor or of an
operator.
"""
function _has_fixed_name(
        name_node::SyntaxNode, imported::Set{String}, known::Set{String}
    )::Bool
    name = string(name_node)
    if is_qualified_name(name_node) || name in imported
        return true
    end

    return is_outer_constructor(name_node, known) || _is_operator_name(name)
end

"""
Checks for whether:
    * public functions are correctly exported
    * private functions are correctly not exported

There seem to be two attitudes with regard to writing Julia modules.

One is to have one-module-per-file in the same way as we do here. If it's
one-module-per-file, this rule works just fine as we have all data we need in the tree
(since if there's only one file per module, the export statement is guaranteed to be
findable).

Another is the typical idiom as can be seen in JuliaSyntax:

module X

include("file_a.jl")
include("file_b.jl")

export fn_file_a, fn_file_b

end

In that case this rule won't help as currently it is not the intent to check the entire
project (or at least, to track in _which_ module a given source file actually resides). As
such, if we want to support the second case then it's not coverable as of yet. This rule
will only be triggered on a module statement. If there is no module to be found in a file
(implying it's either a script or a part of a different module) this rule will not trigger.
"""
function _check(this::Check, ctxt::AnalysisContext, module_node::SyntaxNode)::Nothing
    module_content_node = module_body(module_node)
    all_exported_names = _get_declared_names(module_content_node, is_export)
    all_public_names = _get_declared_names(module_content_node, is_public)
    imported = imported_names(ctxt.root_node)
    known = known_types(ctxt)
    for function_node in _get_function_nodes(module_content_node)
        function_name_node = get_func_name(function_node)
        if !isnothing(function_name_node)
            function_name = string(function_name_node)
            if _has_fixed_name(function_name_node, imported, known)
                continue
            end
            has_underscore = startswith(function_name, "_")
            is_exported = function_name in all_exported_names
            is_api = is_exported || function_name in all_public_names
            if has_underscore && is_api
                declared_as = is_exported ? "Exported" : "Public"
                report_violation(ctxt, this, function_name_node,
                    "$(declared_as) function $(function_name) starts with an underscore.")
            end

            if !has_underscore && !is_api
                report_violation(ctxt, this, function_name_node,
                    "Non-exported function $(function_name) does not start with an " *
                    "underscore.")
            end
        end
    end
    return nothing
end

"Whether `name` is that of an operator, like `==` and `~`, and not a word, like `in`."
function _is_operator_name(name::String)::Bool
    return Base.isoperator(Symbol(name)) && !Base.isidentifier(name)
end

function _get_function_nodes(node::SyntaxNode)::Vector{SyntaxNode}
    return filter(is_function, children(node))
end

"The names in the module statements for which `is_declaration` holds, `export` or `public`."
function _get_declared_names(module_node::SyntaxNode, is_declaration::Function)::Set{String}
    declared_names = Set{String}()
    for child_node in children(module_node)
        if is_declaration(child_node)
            for declared in children(child_node)
                push!(declared_names, string(declared))
            end
        end
    end
    return declared_names
end

end # module UnderscorePrefixForPrivateFunctions
