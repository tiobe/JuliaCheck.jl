module ShortHandFunctionTooComplicated

include("_common.jl")
using JuliaSyntax: sourcetext
using ...Properties: MAX_LINE_LENGTH, expr_depth, expr_size, get_func_name, get_func_body

struct Check<:Analysis.Check end
Analysis.id(::Check) = "short-hand-function-too-complicated"
Analysis.severity(::Check) = 3

"The synopsis of the rule."
const SYNOPSIS = "Short-hand notation with concise functions"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"function", func -> begin
        body = get_func_body(func)
        if !isnothing(body) && kind(body) != K"block"
            _check(this, ctxt, func, body)
        end
    end)
    return nothing
end

function _check(this::Check, ctxt::AnalysisContext, func::SyntaxNode, body::SyntaxNode)::Nothing
    function report()::Nothing
        name = get_func_name(func)
        label = isnothing(name) ? "<unnamed>" : string(name)
        report_violation(ctxt, this, body,
            "Function '$label' is too complex for the shorthand notation; use keyword 'function'."
        )
        return nothing
    end

    line_len = length(sourcetext(func))
    if line_len > MAX_LINE_LENGTH
        report()
    elseif line_len > round(Int, 0.9 * MAX_LINE_LENGTH)
        # The line doesn't exceed the hard length limit, but it's long enough
        # to inspect the "size" of the function definition expression: if the
        # depth is higher than a given limit, or the full size (total number
        # of nodes in the tree) exceeds another limit, we report it, too.
        if expr_depth(body) > 4 || expr_size(body) > 10
            report()
        end
    end
    return nothing
end

end # module ShortHandFunctionTooComplicated
