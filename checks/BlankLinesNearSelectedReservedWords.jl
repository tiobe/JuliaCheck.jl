module BlankLinesNearSelectedReservedWords

using JuliaSyntax: Kind, SHORT_FORM_FUNCTION_FLAG, SourceFile, first_byte, has_flags, head,
    last_byte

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
Analysis.synopsis(::Check) = "Insert one empty line around a multiline block"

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
    last_line = _line_of(source, last_byte(before))
    first_line = _line_of(source, first_byte(after))
    if first_line <= last_line
        return nothing  # Statements on the same line, as in `a; b`, have no gap to check.
    end
    blanks = [_is_blank(source, line) for line in (last_line + 1):(first_line - 1)]
    before_kind, after_kind = _block_kind(before), _block_kind(after)
    involves_block = before_kind != K"None" || after_kind != K"None"

    if !any(blanks) && _needs_empty_line(before_kind, after_kind)
        message = after_kind == K"None" ?
            "Insert an empty line after the multiline block above" :
            "Insert an empty line before this multiline block"
        _report_first_line(this, ctxt, after, message)
    elseif involves_block && _has_run(blanks, 2)
        _report_first_line(
            this, ctxt, after, "Use a single empty line around a multiline block"
        )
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

A block can be wrapped in a docstring or in macro calls, and `f() do ... end` is a `call`
with the `do` block as its last child. A function in the short form `f(x) = x` is no block.
"""
function _block_kind(statement::SyntaxNode)::Kind
    source = statement.source
    if _line_of(source, first_byte(statement)) == _line_of(source, last_byte(statement))
        return K"None"
    end

    node = statement
    while numchildren(node) > 0 && kind(node) in KSet"doc macrocall"
        node = children(node)[end]
    end

    if kind(node) == K"call" && numchildren(node) > 0 && kind(children(node)[end]) == K"do"
        node = children(node)[end]
    end
    is_function = kind(node) == K"function"
    is_short_form = is_function && has_flags(head(node), SHORT_FORM_FUNCTION_FLAG)
    return kind(node) in BLOCK_KINDS && !is_short_form ? kind(node) : K"None"
end

"Report the first line of the code of `node`, without the whitespace around it."
function _report_first_line(
    this::Check, ctxt::AnalysisContext, node::SyntaxNode, message::String
)::Nothing
    code = node.source.code
    start = first_byte(node)
    line_end = something(findnext('\n', code, start), ncodeunits(code) + 1) - 1
    text = rstrip(SubString(code, start, line_end))
    stop = start + ncodeunits(text) - 1
    report_violation(ctxt, this, start:stop, message)
    return nothing
end

_line_of(source::SourceFile, byte::Int)::Int = first(source_location(source, byte))

function _is_blank(source::SourceFile, line::Int)::Bool
    starts = source.line_starts
    text = SubString(source.code, starts[line], prevind(source.code, starts[line+1]))
    return all(isspace, text)
end

"Whether `flags` has at least `min_run` consecutive `true` values."
function _has_run(flags::Vector{Bool}, min_run::Int)::Bool
    run = 0
    for flag in flags
        run = flag ? run + 1 : 0
        if run >= min_run
            return true
        end
    end
    return false
end

end # module BlankLinesNearSelectedReservedWords
