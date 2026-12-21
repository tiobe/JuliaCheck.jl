module BlankLinesNearSelectedReservedWords

using JuliaSyntax: Kind, SHORT_FORM_FUNCTION_FLAG, first_byte, has_flags, head, last_byte,
    source_line
using ...LineHelpers: is_blank_line, trimmed_line_range
using ...SyntaxNodeHelpers: spans_lines, unwrap_statement

include("_common.jl")

"""
Constructs that end with `end`, and that this rule calls a block when they span lines.
"""
const BLOCK_KINDS = KSet"function macro struct module for while if try let do block"

"""
Blocks that define something, which always get an empty line around them.
"""
const DEFINITION_KINDS = KSet"function macro struct module"

struct Check<:Analysis.Check end
Analysis.id(::Check) = "blank-lines-near-selected-reserved-words"
Analysis.severity(::Check) = 7

"The synopsis of the rule."
const SYNOPSIS = "Insert one empty line around a multiline block"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(
        ctxt, n -> kind(n) in KSet"toplevel block", n -> _check(this, ctxt, n)
    )
    return nothing
end

"""
Check each pair of consecutive statements in a list of statements. A multiline block must
be separated by an empty line from the block that follows or precedes it. A multiline
definition (function, macro, struct, module) must also be separated from a single
statement, but a control flow block may be tight to the statement it works on: `x = f()`
and `if x ... end`. More than one empty line around a multiline block is too many.
"""
function _check(this::Check, ctxt::AnalysisContext, statements::SyntaxNode)::Nothing
    nodes = something(children(statements), SyntaxNode[])
    for (before, after) in zip(nodes, Iterators.drop(nodes, 1))
        _check_pair(this, ctxt, before, after)
    end
    return nothing
end

function _check_pair(
    this::Check, ctxt::AnalysisContext, before::SyntaxNode, after::SyntaxNode
)::Nothing
    source = after.source
    last_line = source_line(source, last_byte(before))
    first_line = source_line(source, first_byte(after))
    if first_line <= last_line
        return nothing  # Statements on the same line, as in `a; b`, have no gap to check.
    end
    blanks = [is_blank_line(source, line) for line in (last_line + 1):(first_line - 1)]
    before_kind, after_kind = _block_kind(before), _block_kind(after)
    involves_block = before_kind != K"None" || after_kind != K"None"

    message = nothing
    if !any(blanks) && _needs_empty_line(before_kind, after_kind)
        message = after_kind == K"None" ?
            "Insert an empty line after the multiline block above" :
            "Insert an empty line before this multiline block"
    elseif involves_block && any(blanks[1:end-1] .& blanks[2:end])
        message = "Use a single empty line around a multiline block"
    end

    if !isnothing(message)
        report_violation(ctxt, this, trimmed_line_range(source, first_line), message)
    end
    return nothing
end

"""
Whether two consecutive statements without an empty line between them break the rule.
Each kind is that of the multiline block, or `K"None"` if the statement is not one.
"""
function _needs_empty_line(before_kind::Kind, after_kind::Kind)::Bool
    if before_kind == K"None" || after_kind == K"None"
        return before_kind in DEFINITION_KINDS || after_kind in DEFINITION_KINDS
    end
    return true
end

"""
The kind of the block that `statement` is, or `K"None"` if it is not a multiline block.
A function in the short form `f(x) = x` is no block.
"""
function _block_kind(statement::SyntaxNode)::Kind
    node = unwrap_statement(statement)
    is_function = kind(node) == K"function"
    is_short_form = is_function && has_flags(head(node), SHORT_FORM_FUNCTION_FLAG)
    is_block = spans_lines(statement) && kind(node) in BLOCK_KINDS && !is_short_form
    return is_block ? kind(node) : K"None"
end

end # module BlankLinesNearSelectedReservedWords
