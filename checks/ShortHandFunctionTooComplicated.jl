module ShortHandFunctionTooComplicated

using JuliaSyntax: JuliaSyntax as JS
using ...LineHelpers: full_line_range
using ...Properties: MAX_LINE_LENGTH, expr_depth, expr_size, get_func_name, get_func_body

include("_common.jl")

"""
The part of the line length limit that a line has to be longer than to be nearly too long.
"""
const NEARLY_TOO_LONG = 0.9

"The depth of the expression tree that the body of a nearly too long function may have."
const MAX_BODY_DEPTH = 4

"The number of nodes that the body of a nearly too long function may have."
const MAX_BODY_SIZE = 10

"""
The check has no option of its own. It takes `max_line_length` from `line-length-limit`,
`MAX_LINE_LENGTH` if that is not set.
"""
struct Check <: Analysis.AbstractCheck
    max_line_length::Int

    function Check(; max_line_length::Int=MAX_LINE_LENGTH)
        if max_line_length < 1
            throw(ArgumentError("max_line_length must be 1 or more: $max_line_length"))
        end
        return new(max_line_length)
    end
end

Analysis.id(::Check) = "short-hand-function-too-complicated"
Analysis.severity(::Check) = 3
Analysis.shared_options(::Type{Check}) = (max_line_length="line-length-limit",)
Analysis.synopsis(::Check) = "Short-hand notation with concise functions"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"function", func -> begin
        body = get_func_body(func)
        if !isnothing(body) && kind(body) != K"block"
            _check(this, ctxt, func, body)
        end
    end)
    return nothing
end

function _check(
    this::Check, ctxt::AnalysisContext, func::SyntaxNode, body::SyntaxNode
)::Nothing
    function report()::Nothing
        name = get_func_name(func)
        label = isnothing(name) ? "<unnamed>" : string(name)
        report_violation(ctxt, this, body,
            "Function '$label' is too complex for the shorthand notation; use keyword " *
            "'function'."
        )
        return nothing
    end

    line_len = _longest_line_length(func)
    if line_len > this.max_line_length
        report()
    elseif line_len > round(Int, NEARLY_TOO_LONG * this.max_line_length)
        # The line doesn't exceed the hard length limit, but it's long enough
        # to inspect the "size" of the function definition expression: if the
        # depth is higher than a given limit, or the full size (total number
        # of nodes in the tree) exceeds another limit, we report it, too.
        if expr_depth(body) > MAX_BODY_DEPTH || expr_size(body) > MAX_BODY_SIZE
            report()
        end
    end
    return nothing
end

"""
The number of characters of the longest line of the definition `func`, each counted from the
start of the line, so with its indentation and what is before the definition, to the end of
the line or of the definition. A comment after the definition is not counted.
"""
function _longest_line_length(func::SyntaxNode)::Int
    source = func.source
    definition = JS.byte_range(func)
    longest = 0
    line_start = first(full_line_range(source, first(definition)))
    while line_start <= last(definition)
        line = full_line_range(source, line_start)
        stop = thisind(source.code, min(last(line), last(definition)))
        text = chomp(SubString(source.code, line_start, stop))
        longest = max(longest, length(text))
        line_start = last(line) + 1
    end
    return longest
end

end # module ShortHandFunctionTooComplicated
