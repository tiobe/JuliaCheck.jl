module SpaceAroundBinaryInfixOperators

using JuliaSyntax:
    @KSet_str,
    is_infix_op_call,
    SourceFile,
    JuliaSyntax as JS
using ...Properties: call_style, get_macro_name, is_infix_operator, is_name_value_pair,
    is_type_op,
    MACROS_WITHOUT_SCOPE
using ...TypeAliasHelpers: is_known_type
using ...WhitespaceHelpers:
    char_range,
    followed_by_comment,
    normalize_range,
    operator_token_ranges,
    combine_ranges,
    find_whitespace_range

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "space-around-binary-infix-operators"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) =
    "Selected binary infix operators and the = character are followed and preceded by a " *
    "single space"

"""
Kinds for which the rule will assert no whitespace surrounds them
"""
const NO_WHITESPACE_KINDS = ["^"]
"""
Kinds for which the surrounding whitespace is not checked. The `...` of a splat or of a
slurped argument is not a binary operator.
"""
const EXCLUDED_KINDS = [":", ".", "..."]

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    known = known_types(ctxt)
    register_syntaxnode_action(
        ctxt,
        _node_applicable,
        node -> _check_whitespace(this, ctxt, node, known)
    )
    return nothing
end

function _node_applicable(node::SyntaxNode)::Bool
    if !is_infix_operator(node) ||
            _is_without_operands(node) ||
            _is_macro_option(node) ||
            is_type_op(node) ||
            # No spaces around the '=' of a keyword argument, see
            # avoid-extraneous-whitespace-between-open-and-close-characters
            is_name_value_pair(node) ||
            _get_operator_string(_get_op_node(node)) in EXCLUDED_KINDS
        return false
    end
    return true
end

"""
Whether the operator `node` is not used between two operands: it is a value or the name of a
method, as in `reduce(&, values)` and `(&)(a, b) = a`, or it is written before its only
operand, as in the interpolation `\$(x)` and in `&x`.
"""
function _is_without_operands(node::SyntaxNode)::Bool
    return JS.is_leaf(node) || (kind(node) in KSet"$ &" && numchildren(node) == 1)
end

"""
Whether `node` is the `name=value` of an option of a macro, like `atol=1e-8` in
`@test x ≈ y atol=1e-8`, which is written like a keyword argument.

It cannot be told from the call what a macro does with its arguments. An assignment is taken
to be an option when it gives a value to a plain name, the macro has other arguments too,
and it is not one of `MACROS_WITHOUT_SCOPE`, which run their code as it is: the assignments
of `@inbounds x[i] = v`, `@async result = f()` and `@time "label" result = f()` are not
options.
"""
function _is_macro_option(node::SyntaxNode)::Bool
    call = node.parent
    if kind(node) != K"=" || isnothing(call) || kind(call) != K"macrocall"
        return false
    end
    # The first child of a macro call is the name of the macro.
    return numchildren(call) > 2 && kind(first(children(node))) == K"Identifier" &&
        !(get_macro_name(call) in MACROS_WITHOUT_SCOPE)
end

function _check_whitespace(
    this::Check, ctxt::AnalysisContext, node::SyntaxNode, known::Set{String}
)::Nothing
    op_node = _get_op_node(node)
    no_space =
        _is_in_index(node, known) ||
        _get_operator_string(op_node) in NO_WHITESPACE_KINDS
    op_ranges = _find_operator_ranges(node)
    for op_range in op_ranges
        if !isnothing(op_range)
            expected_ws_length = no_space ? 0 : 1
            start_whitespace = find_whitespace_range(
                node.source.code, op_range.start, forward=false
            )
            end_whitespace = find_whitespace_range(
                node.source.code, op_range.stop, forward=true
            )

            start_ws_ok = _whitespace_ok(start_whitespace, expected_ws_length, node.source)
            end_ws_ok = (
                _whitespace_ok(end_whitespace, expected_ws_length, node.source) ||
                # Whitespace before inline comment is allowed
                followed_by_comment(end_whitespace, node.source)
            )

            if !(start_ws_ok && end_ws_ok)
                full_range = char_range(
                    node.source,
                    combine_ranges([start_whitespace, op_range, end_whitespace])
                )
                expected = no_space ? "no" : "single"
                operator = JS.view(node.source, op_range)
                msg = "Expected $expected whitespace around '$operator'."
                report_violation(
                    ctxt,
                    this,
                    source_location(node.source, full_range.start),
                    char_range(node.source, full_range),
                    msg
                )
            end
        end
    end
    return nothing
end

"""
Whether `node` is part of an index, like `i+1` in `values[i+1]`. A call of a function or an
anonymous function starts afresh: what is in it is not part of the index, as in
`values[f(i + 1)]`, unless it has an index of its own. The brackets of a typed array, as in
`Float64[x + 1, y]`, are not an index.
"""
function _is_in_index(node::SyntaxNode, known::Set{String})::Bool
    current = node
    while !isnothing(current)
        if kind(current) == K"->" || call_style(current) == :call
            return false
        end
        current = current.parent
        if !isnothing(current) && kind(current) == K"ref" &&
                !_is_typed_array(current, known)
            return true
        end
    end
    return false
end

"""
Whether the `ref` node makes an array with a type for its elements, `Int[a, b]`: the syntax
is that of an index, `values[a, b]`, so this is only so when the name is that of a known
type.
"""
function _is_typed_array(node::SyntaxNode, known::Set{String})::Bool
    return is_known_type(first(children(node)), known)
end

function _whitespace_ok(
    whitespace_range::UnitRange{Int},
    expected_length::Int,
    source::SourceFile
)::Bool
    text = JS.view(source, whitespace_range)
    if contains(text, '\n')
        return true # If whitespace spans multiple lines, rule does not apply
    end
    return length(whitespace_range) == expected_length
end

"""
Find all byte ranges of the operator in the given SyntaxNode.
"""
function _find_operator_ranges(node::SyntaxNode)::Vector{UnitRange{Int}}
    if kind(node) == K"dotcall"
        dotrange = _find_dotcall_range(node)
        if !isnothing(dotrange)
            return [dotrange]
        end
    end
    # A chain like `a + b + c` has more than one operator.
    return operator_token_ranges(node, _get_operator_string(_get_op_node(node)))
end

"""
Get the node representing the operator in an infix operation.
E.g. in the node for `a + b`, return the node representing `+`.
"""
function _get_op_node(node::SyntaxNode)::SyntaxNode
    if is_infix_op_call(node) && numchildren(node) >= 2
        return node.children[2]
    else
        return node
    end
end

"""
Find the byte range of the dot and the following operator in a dotcall node.
E.g. in `a .+ b`, find the range of `.+`.
"""
function _find_dotcall_range(node::SyntaxNode)::Union{UnitRange{Int}, Nothing}
    if kind(node) != K"dotcall"
        return nothing
    end
    # Only check direct children, to avoid matching nested dotcalls
    g_cs = node.raw.children
    dot_idx = findfirst(c -> kind(c) == K".", g_cs)
    op_idx = nextind(g_cs, dot_idx)
    _, rel_start_pos, _ = JS.child_position_span(node.raw, dot_idx)
    _, rel_end_pos, end_span = JS.child_position_span(node.raw, op_idx)
    dotcall_range = (rel_start_pos):(rel_end_pos + end_span - 1)
    return normalize_range(node, dotcall_range)
end

"""
Get the string representation of the operator represented by the given SyntaxNode.
This is needed because operators are parsed with kind Identifier, and we need to get the
actual operator type.
"""
function _get_operator_string(node::SyntaxNode)::String
    if node.val isa Symbol
        # For operators with kind Identifier, get the operator type from the 'val' field.
        return String(node.val)
    else
        return kind(node) |> string
    end
end

end # module SpaceAroundBinaryInfixOperators
