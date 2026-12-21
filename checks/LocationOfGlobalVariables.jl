module LocationOfGlobalVariables

include("_common.jl")

using ...GlobalVariableHelpers: constant_assignments
using ...Properties: haschildren, is_export, is_global_decl, is_import, is_mod_toplevel
using ...TypeAliasHelpers: is_type_alias, uses_known_type

struct Check<:Analysis.Check end
Analysis.id(::Check) = "location-of-global-variables"
Analysis.severity(::Check) = 7
function Analysis.synopsis(::Check)
    return "Global variables should be placed at the top of a module or file"
end

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    known = known_types(ctxt)
    register_syntaxnode_action(ctxt, is_global_decl, n -> begin
        _check(this, ctxt, n, known)
    end)
    return nothing
end

function _check(
        this::Check, ctxt::AnalysisContext, glob_decl::SyntaxNode, known::Set{String}
    )::Nothing
    @assert is_global_decl(glob_decl) "Expected a global declaration node, got $(kind(glob_decl))"
    if _is_part_of_declaration(glob_decl)
        # `global const A = 1` and `const global A = 1` have two nodes that match, and the
        # outer one is the declaration that is checked.
        return nothing
    end
    toplevel = glob_decl.parent
    if !is_mod_toplevel(toplevel)
        # If the global declaration is not at the top level of a module, we
        # don't check it.
        return
    end
    if _is_alias_of_declared_type(glob_decl, known)
        # It is written after the type that it names, and cannot be placed above it.
        return nothing
    end
    for node in children(toplevel)
        if node === glob_decl
            return # we are done
        end
        if _is_allowed_before_const(node)
            continue
        end
        # Docstring constructions depend on whether the second child node is in the 'allowed list'.
        # First child is the docstring. Second child is the node we need to check.
        if kind(node) == K"doc"
            commented_node = children(node)[2]
            if _is_allowed_before_const(commented_node)
                continue
            end
        end
        report_violation(ctxt, this, glob_decl, synopsis(this))

        return nothing
    end
    return nothing
end

"Whether `node` is the `const` of `global const`, or the `global` of `const global`."
function _is_part_of_declaration(node::SyntaxNode)::Bool
    parent = node.parent
    if isnothing(parent)
        return false
    end
    return kind(node) in KSet"global const" && kind(parent) in KSet"global const"
end

"""
Whether `glob_decl` is a type alias of a type that the file declares, as `const Points =
Vector{Point}` is after `struct Point ... end`: a type alias is not a variable, and this one
has to come after the declaration that it uses. An alias of the types of `Base` can be at
the top, and it is not left out.
"""
function _is_alias_of_declared_type(glob_decl::SyntaxNode, known::Set{String})::Bool
    # The `const` of `global const A = ...` is the child of the `global`.
    const_node = kind(glob_decl) == K"global" && haschildren(glob_decl) ?
        first(children(glob_decl)) : glob_decl
    assignments = constant_assignments(const_node)
    return !isempty(assignments) && all(assignments) do assignment
        is_type_alias(assignment, known) && uses_known_type(assignment, known)
    end
end

# Imports, exports, (other) global declarations are allowed
# to be present before global declarations.
function _is_allowed_before_const(node::SyntaxNode)::Bool
    return is_import(node) || is_export(node) || is_global_decl(node)
end

end # LocationOfGlobalVariables
