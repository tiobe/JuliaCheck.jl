module UseAmericanEnglish

using ...CommentHelpers: contains_comments, get_comments, get_range, get_text
using JuliaSyntax: byte_range

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "use-american-english"
Analysis.severity(::Check) = 9
Analysis.synopsis(::Check) = "Comments should be in the American-English language"

"The file with the British spellings, one on each line."
const WORD_LIST_PATH = joinpath(@__DIR__, "_config", "words_en-GB.txt")
include_dependency(WORD_LIST_PATH) # Mark the file as precompilation dependency

"""
The British spellings, each with its line in the word list: a report names the words that it
found in the order of the list.
"""
const BRITISH_WORDS =
    Dict(word => line for (line, word) in enumerate(readlines(WORD_LIST_PATH)))

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, contains_comments, n -> _check_comment(this, ctxt, n))
    register_syntaxnode_action(
        ctxt, n -> kind(n) == K"doc", n -> _check_docstring(this, ctxt, n)
    )
    return nothing
end

function _check_docstring(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    string_node = children(node)[1]
    text = sourcetext(string_node)
    _check_for_british_spellings(this, ctxt, text, byte_range(string_node))
    return nothing
end

function _check_comment(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    comments = get_comments(node)
    for c in comments
        _check_for_british_spellings(this, ctxt, get_text(c), get_range(c))
    end
    return nothing
end

function _check_for_british_spellings(
        this::Check, ctxt::AnalysisContext, text::AbstractString, range::UnitRange
    )::Nothing
    british_words = _british_words_in(text)
    if !isempty(british_words)
        words = join(british_words, ", ")
        report_violation(ctxt, this, range, "Text contains British spelling: $words.")
    end
    return nothing
end

"The British spellings in `text`, each once, in the order of the word list."
function _british_words_in(text::AbstractString)::Vector{String}
    words = [String(m.match) for m in eachmatch(r"\w+", lowercase(text))]
    found = unique!(filter!(word -> haskey(BRITISH_WORDS, word), words))
    return sort!(found; by=word -> BRITISH_WORDS[word])
end

end # module UseAmericanEnglish
