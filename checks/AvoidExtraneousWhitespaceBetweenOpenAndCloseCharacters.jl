module AvoidExtraneousWhitespaceBetweenOpenAndCloseCharacters

using ...BracketHelpers: CLOSING_BRACKETS, OPENING_BRACKETS, is_in_checked_brackets
using JuliaSyntax: SourceFile, is_prefix_call
using ...Properties: is_root_node

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "avoid-extraneous-whitespace-between-open-and-close-characters"
Analysis.severity(::Check) = 7
Analysis.synopsis(::Check) =
    "Avoid extraneous whitespace inside parentheses, square brackets or braces"

"""
Whether white space is checked. `owner` is the node that it belongs to: for white space just
inside a bracket the node of the bracket, and otherwise the node at the white space itself.
`inner` is the node at white space that is just inside a bracket.
"""
function _should_check(
    owner::Union{SyntaxNode, Nothing}, inner::Union{SyntaxNode, Nothing}=nothing
)::Bool
    if isnothing(owner)
        return false
    elseif is_in_checked_brackets(owner)
        return true
    end
    # Parentheses around a pair are no node of their own, as in `x = ( a => b)`.
    return !isnothing(inner) && _is_pair(inner)
end

function _is_pair(node::SyntaxNode)::Bool
    if kind(node) != K"call" || is_prefix_call(node)
        return false
    end
    return sourcetext(node.children[2]) == "=>"
end

function _check(this::Check, ctxt::AnalysisContext, sf::SourceFile)::Nothing
    for i in eachindex(ctxt.greenleaves)
        if i == firstindex(ctxt.greenleaves) || i == lastindex(ctxt.greenleaves)
            # Skip first and last tokens to prevent out of bounds
            continue
        end
        cur = ctxt.greenleaves[i]
        next = ctxt.greenleaves[i+1]

        if kind(cur) != K"Whitespace"
            # Only produce violations for whitespace nodes (ignore whitespace with newlines)
            continue
        elseif kind(next) == K"Comment"
            # Skip whitespace that is followed by a comment
            continue
        end

        pos = cur.range.start
        prev = ctxt.greenleaves[i-1]
        prev_leaf_text = sourcetext(prev)
        next_leaf_text = sourcetext(next)
        after_opening = prev_leaf_text in OPENING_BRACKETS
        at_bracket = after_opening || next_leaf_text in CLOSING_BRACKETS
        node = find_syntaxnode_at_position(ctxt, pos)
        # The node at white space can be inside the brackets, like `a+b` in `f( a+b)`, as
        # its range starts with that white space. The node at the bracket is the outer one.
        is_checked = if at_bracket
            bracket = after_opening ? prev : next
            _should_check(find_syntaxnode_at_position(ctxt, bracket.range.start), node)
        else
            _should_check(node)
        end

        if !is_checked
            continue
        end

        expected_spaces = nothing
        location_msg = ""
        # The space next to a comma or semicolon is left to
        # single-space-after-commas-and-semicolons, except just inside a bracket.
        separators = KSet", ;"
        by_separator = kind(prev) in separators || kind(next) in separators
        if by_separator && !at_bracket
            continue
        end

        if prev_leaf_text in OPENING_BRACKETS || prev_leaf_text == "="
            expected_spaces = 0 # No space after open delimiter
            location_msg = " after '$prev_leaf_text'"
        elseif next_leaf_text in CLOSING_BRACKETS || next_leaf_text == "="
            expected_spaces = 0 # No space before close delimiter
            location_msg = " before '$next_leaf_text'"
        else
            expected_spaces = 1 # Exactly one space between elements
            location_msg = " between '$prev_leaf_text' and '$next_leaf_text'"
        end

        if !isnothing(expected_spaces) && length(cur.range) != expected_spaces
            spaces = expected_spaces == 1 ? "space" : "spaces"
            msg = "Expected $expected_spaces " * spaces * location_msg
            report_violation(ctxt, this, source_location(sf, pos), cur.range, msg)
        end
    end
    return nothing
end

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, root -> _check(this, ctxt, root.source))
    return nothing
end

end # module AvoidExtraneousWhitespaceBetweenOpenAndCloseCharacters
