module BracketHelpers

using JuliaSyntax: SyntaxNode, kind, has_flags, head, PARENS_FLAG, is_prefix_call,
    @KSet_str, @K_str
using ..Properties: is_name_value_pair

export CLOSING_BRACKETS
export is_in_checked_brackets
export OPENING_BRACKETS

"The brackets that open a list, as the texts of their tokens."
const OPENING_BRACKETS = ("(", "[", "{")

"The brackets that close a list, as the texts of their tokens."
const CLOSING_BRACKETS = (")", "]", "}")

"""
Syntax node types for which whitespace should be checked.
See https://docs.julialang.org/en/v1/devdocs/ast/#Bracketed-forms for an overview.
"""
const BRACKETED_KINDS = KSet"
    ref
    typed_vcat
    typed_hcat
    typed_ncat
    curly
    vect
    hcat
    vcat
    ncat
    comprehension
    typed_comprehension
    tuple
    parameters
    "

"""
Whether `avoid-extraneous-whitespace-between-open-and-close-characters` checks the white
space in `node`, the node at the position of that white space.
"""
function is_in_checked_brackets(node::SyntaxNode)::Bool
    # Spaces around the '=' of a keyword argument, and in a row of a matrix, belong to the
    # parent.
    relnode = is_name_value_pair(node) || kind(node) == K"row" ? node.parent : node
    if kind(relnode) == K"block"
        # Only `(a; b; c)`: a `block` is also used for struct default value assignments.
        return has_flags(head(relnode), PARENS_FLAG)
    elseif kind(relnode) == K"call"
        # Normal prefix function calls, f(a, b), and not operator calls
        return is_prefix_call(relnode)
    end
    return kind(relnode) in BRACKETED_KINDS
end

end # module BracketHelpers
