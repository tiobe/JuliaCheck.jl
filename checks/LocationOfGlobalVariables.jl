module LocationOfGlobalVariables

include("_common.jl")

using ...GlobalVariableHelpers: constant_assignments
using ...Properties: haschildren, is_export, is_global_decl, is_import, is_mod_toplevel, is_public
using ...TypeAliasHelpers: is_type_alias, uses_known_type

struct Check <: Analysis.Check end
Analysis.id(::Check) = "location-of-global-variables"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) =
    "Global variables should be placed at the top of a module or file"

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

    if _comes_after_other_code(glob_decl)
        report_violation(ctxt, this, glob_decl, synopsis(this))
    end
    return nothing
end

"""
Whether `glob_decl` comes after some code that is not an import, an `export`, a `public`
statement or another global declaration, in the module or file that it is in. It is the declaration that is
misplaced, so it is reported once, however much code there is before it.
"""
function _comes_after_other_code(glob_decl::SyntaxNode)::Bool
    for node in children(glob_decl.parent)
        if node === glob_decl
            return false
        elseif !_is_allowed_before_global(node)
            return true
        end
    end
    return false
end

"""
Whether `node` can come before a global declaration: an import, an `export`, a `public`
statement or a global declaration, with or without a docstring in front of it.
"""
function _is_allowed_before_global(node::SyntaxNode)::Bool
    if _is_allowed_before_const(node)
        return true
    elseif kind(node) == K"doc"
        # Docstring constructions depend on whether the second child node is in the
        # 'allowed list'. The first child is the docstring, the second one is what it
        # documents.
        return _is_allowed_before_const(children(node)[2])
    end
    return false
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

# Imports, exports, `public` statements and (other) global declarations are allowed
# to be present before global declarations.
function _is_allowed_before_const(node::SyntaxNode)::Bool
    return is_import(node) || is_export(node) || is_public(node) || is_global_decl(node)
end

end # LocationOfGlobalVariables
