module LimitNestingOfOpenAndCloseCharacters

using JuliaSyntax: GreenNode
using ...Properties: is_root_node

include("_common.jl")

"The most pairs of brackets and quotation marks that may be nested inside each other."
const MAX_NESTING = 3

"""
The check has one option, `max_nesting`: the most pairs that may be nested inside each
other, `MAX_NESTING` by default. Set it from the command line with
`--option limit-nesting-of-open-and-close-characters:max_nesting=4`, or with `--enable`
and the same setting, which checks only this rule.
"""
struct Check <: Analysis.Check
    max_nesting::Int

    function Check(; max_nesting::Int=MAX_NESTING)
        if max_nesting < 1
            throw(ArgumentError("max_nesting must be 1 or more: $max_nesting"))
        end
        return new(max_nesting)
    end
end
Analysis.id(::Check) = "limit-nesting-of-open-and-close-characters"
Analysis.severity(::Check) = 5
Analysis.options(::Type{Check}) = (max_nesting=Int,)

function Analysis.synopsis(::Check)::String
    return "Limit the number of paired characters like (), [], \"\" and {}"
end

"The tokens that open a pair of brackets."
const OPENING_KINDS = KSet"( [ {"

"The tokens that open and close a string, `\"...\"` and `\"\"\"...\"\"\"`."
const QUOTE_KINDS = (K"\"", K"\"\"\"")

"""
A pair, of brackets or of quotation marks, that is nested deeper than the limit:
the bytes of the character that opens it, how many pairs are nested at that point,
`level`, and `group`, the number of the outermost pair that it is inside.
"""
struct DeepPair
    range::UnitRange{Int}
    level::Int
    group::Int
end

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report each expression in which pairs are nested deeper than `this.max_nesting`: one
violation for each outermost pair that has a pair nested too deep inside. The violation is
on the first character that opens a pair too deep, and tells how deep the expression goes.

This goes over the green tree and not over the syntax nodes, because the syntax tree has
no parentheses: JuliaSyntax drops them, and `(a + b)` is the node of `a + b`.
"""
function _check(this::Check, ctxt::AnalysisContext, root::SyntaxNode)::Nothing
    found = DeepPair[]
    _walk!(found, Ref(0), this.max_nesting, root.raw, 0, 0, root.data.position)

    by_group = Dict{Int, Vector{DeepPair}}()
    for pair in found
        push!(get!(by_group, pair.group, DeepPair[]), pair)
    end
    reports = [
        (first(members).range, maximum(pair.level for pair in members))
        for members in values(by_group)
    ]
    for (range, level) in sort!(reports; by=report -> first(first(report)))
        report_violation(ctxt, this, range,
            "This expression nests $level pairs of brackets and quotation marks, " *
            "but the limit is $(this.max_nesting).")
    end
    return nothing
end

"""
Collect in `found` the pairs inside `node`, which starts at byte `position`, that are
nested deeper than `limit`. `level` is how many pairs enclose `node`, and `group`
is the number of the outermost one, or 0 if there is none. `groups` counts the outermost
pairs seen so far.

The pairs are not nodes: the characters that open and close a pair are children of the
node that they delimit, so the siblings after the opening one are inside the pair. The
closing character is the last child, and a node never has a second pair after it (`f(a)(b)`
is a call of a call), so there is no need to look for the closing characters. A string is a
node that starts and ends with the quotation marks. A statement block starts counting
again: the statements of a function or `begin` body inside brackets, as in
`f(x -> begin ... end)`, are expressions of their own.
"""
function _walk!(
        found::Vector{DeepPair}, groups::Ref{Int}, limit::Int, node::GreenNode,
        level::Int, group::Int, position::Int,
    )::Nothing
    parts = children(node)
    if isnothing(parts) || isempty(parts)
        return nothing
    end

    if _is_statement_block(node, parts)
        level, group = 0, 0
    elseif kind(node) == K"string" && kind(first(parts)) in QUOTE_KINDS
        quote_range = _span_of(first(parts), position)
        level, group = _open_pair!(found, groups, limit, level, group, quote_range)
    end

    for part in parts
        if kind(part) in OPENING_KINDS
            part_range = _span_of(part, position)
            level, group = _open_pair!(found, groups, limit, level, group, part_range)
        else
            _walk!(found, groups, limit, part, level, group, position)
        end
        position += part.span
    end
    return nothing
end

"""
Whether `node` is a block of statements, like the body of a function. A block that starts
with `(`, as in `(a; b)`, is a pair of parentheses instead.
"""
function _is_statement_block(node::GreenNode, parts::AbstractVector)::Bool
    return kind(node) == K"block" && kind(first(parts)) != K"("
end

"The bytes of a token that starts at `position`."
function _span_of(token::GreenNode, position::Int)::UnitRange{Int}
    return position:(position + token.span - 1)
end

"""
Enter a pair that opens at `range`, inside `level` pairs of group `group`. Return the level
inside the new pair, and its group, which is a new one if the pair is an outermost one.
The pair is recorded in `found` if it is nested deeper than `limit`.
"""
function _open_pair!(
        found::Vector{DeepPair}, groups::Ref{Int}, limit::Int, level::Int, group::Int,
        range::UnitRange{Int},
    )::Tuple{Int, Int}
    level += 1

    if level == 1
        groups[] += 1
        group = groups[]
    end

    if level > limit
        push!(found, DeepPair(range, level, group))
    end
    return level, group
end

end # module LimitNestingOfOpenAndCloseCharacters
