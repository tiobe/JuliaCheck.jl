module DocumentConstants

using ...Properties: find_lhs_of_kind, get_macro_name, haschildren, is_constant, is_module, is_struct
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

    if _has_docstring(const_node)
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
            if !(string(const_id) in _names_documented_in_module(const_node))
                report_violation(ctxt, this, const_node,
                        "Const value '$(string(const_id))' has no docstring"
                        )
            end
        end
    end
    return nothing
end

"""
Whether the `const` node has a docstring in front of it, written as a string or with `@doc`,
as in `@doc "..." const A = 1`. A `global` or a macro call can be between the two.
"""
function _has_docstring(node::SyntaxNode)::Bool
    parent = node.parent
    while !isnothing(parent) && kind(parent) in KSet"macrocall global doc"
        if kind(parent) == K"doc" || _is_doc_call_of(parent, node)
            return true
        end
        node, parent = parent, parent.parent
    end
    return false
end

"Whether `call` is `@doc` with a docstring and `documented` as its arguments."
function _is_doc_call_of(call::SyntaxNode, documented::SyntaxNode)::Bool
    # The children of the call are the name of the macro and its arguments.
    return get_macro_name(call) == "@doc" && numchildren(call) >= 3 &&
        last(children(call)) === documented
end

"""
The names that get a docstring in a statement of their own in the module, or the file, that
`node` is in: `"..." A` and `@doc "..." A`.
"""
function _names_documented_in_module(node::SyntaxNode)::Set{String}
    scope = node
    while !isnothing(scope.parent) && !(kind(scope) == K"block" && is_module(scope.parent))
        scope = scope.parent
    end
    names = Set{String}()
    _add_documented_names!(names, scope)
    return names
end

function _add_documented_names!(names::Set{String}, scope::SyntaxNode)::Nothing
    for statement in something(scope.children, SyntaxNode[])
        if kind(statement) == K"toplevel" # Statements on one line, separated by `;`
            _add_documented_names!(names, statement)
        elseif kind(statement) in KSet"doc macrocall"
            documented = last(children(statement))
            is_documented = kind(statement) == K"doc" ||
                _is_doc_call_of(statement, documented)
            if is_documented && kind(documented) == K"Identifier"
                push!(names, string(documented))
            end
        end
    end
    return nothing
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
