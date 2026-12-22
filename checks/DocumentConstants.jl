module DocumentConstants

using ...Properties: find_lhs_of_kind, get_macro_name, haschildren, is_constant, is_struct
using ...SyntaxNodeHelpers: find_descendants
using ...TypeAliasHelpers: is_type_alias

include("_common.jl")

struct Check <: Analysis.Check end
Analysis.id(::Check) = "document-constants"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) = "Constants must have a docstring"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    known = known_types(ctxt)
    register_syntaxnode_action(ctxt, n -> kind(n) == K"const", n -> begin
        _check(this, ctxt, n, known)
    end)
    return nothing
end

function _check(
        this::Check, ctxt::AnalysisContext, const_node::SyntaxNode, known::Set{String}
    )::Nothing
    @assert kind(const_node) == K"const" "Expected a [const] const_node, got $(kind(const_node))."

    if kind(const_node.parent) == K"doc" || _is_documented_by_macro(const_node)
        return nothing # Nothing to report: there is a docstring already
    end

    # A `const` field of a struct is not a constant of the program: it has no `=` (and
    # a docstring there is not expected), or a default value in a `@kwdef` struct.
    if _is_struct_field(const_node)
        return nothing
    end

    # Find first (typically only) assignment underneath [const] node
    assignments = find_descendants(n -> kind(n) == K"=", const_node, true)
    if !isempty(assignments) && length(children(first(assignments))) >= 2
        assignment = first(assignments)
        if !_is_type(assignment, known)
            const_id = find_lhs_of_kind(K"Identifier", const_node)
            report_violation(ctxt, this, const_node,
                    "Const value '$(string(const_id))' has no docstring"
                    )
        end
    end
    return nothing
end

"""
Whether `node` is what a call of `@doc` documents, as in `@doc "..." const A = 1`: its last
argument, after the docstring. A `global` or another macro call can be between the two.
"""
function _is_documented_by_macro(node::SyntaxNode)::Bool
    parent = node.parent
    while !isnothing(parent) && kind(parent) in KSet"macrocall global"
        # The children of the call are the name of the macro and its arguments.
        is_doc_call = get_macro_name(parent) == "@doc" && numchildren(parent) >= 3
        if is_doc_call && last(children(parent)) === node
            return true
        end
        node, parent = parent, parent.parent
    end
    return false
end

"""
Whether the assignment of a constant has a type as its value, and so has no value to
document. RM-37765: a parameterized type, `Union{...}` and others, whatever the left-hand
side is. The other type aliases are those of `is_type_alias`: with `where` clauses, and the
name of a type that is known.
"""
function _is_type(assignment::SyntaxNode, known::Set{String})::Bool
    return kind(children(assignment)[2]) == K"curly" || is_type_alias(assignment, known)
end

"""
Whether `node` is a field of a struct: a child of the body of the struct, like
`const bits::Vector{UInt64}`. A macro call or a docstring can wrap the field, as in
`@annotate const limit::Int = 10`, so those are looked through. A `const` inside the body of an
inner constructor does not count: the `block` it is in belongs to a `function`.
"""
function _is_struct_field(node::SyntaxNode)::Bool
    parent = node.parent
    while !isnothing(parent) && kind(parent) in KSet"macrocall doc"
        parent = parent.parent
    end
    return !isnothing(parent) && kind(parent) == K"block" &&
           !isnothing(parent.parent) && is_struct(parent.parent)
end

end # module DocumentConstants
