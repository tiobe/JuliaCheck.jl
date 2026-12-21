module CopyrightHelpers

using ..CharacterHelpers: without_byte_order_mark
using ..CommentHelpers: Comment
using JuliaSyntax: @K_str, @KSet_str, SyntaxNode, kind, JuliaSyntax as JS
using ..WhitespaceHelpers: normalized_green_child_range

export COPYRIGHT_MARKERS
export first_code_start
export has_copyright_marker
export leading_comments
export names_owner
export read_company_names

"The byte at which something starts, or `nothing` if there is none."
const NullableByte = Union{Int, Nothing}

"""
The texts that make a comment a copyright notice: the copyright symbol, `(C)` and
`Copyright`. The last two are matched without looking at case.
"""
const COPYRIGHT_MARKERS = ("©", "(c)", "copyright")

"""
The company names in the file `path`, one on each line, without the white space around them.
Blank lines are skipped, and so is a byte order mark at the start of the file. Both
`\\n` and `\\r\\n` end a line. Throws an `ArgumentError` if the file cannot be read, so
that a wrong path is found before the first file is checked.
"""
function read_company_names(path::AbstractString)::Vector{String}
    if !isfile(path)
        throw(ArgumentError("'$path' is not a file."))
    end
    text = try
        read(path, String)
    catch err
        reason = sprint(showerror, err)
        throw(ArgumentError("'$path' cannot be read: $reason"))
    end
    names = strip.(split(without_byte_order_mark(text), '\n'))
    return String.(filter(!isempty, names))
end

"""
The comments at the start of the file of `root`, in source order: all the comments before
the first token that is not a comment, white space or a line break. A docstring, a
statement or a `module` ends them.
"""
function leading_comments(root::SyntaxNode)::Vector{Comment}
    green_children = something(JS.children(root.raw), [])
    first_code = findfirst(_is_code, green_children)
    last_leading = isnothing(first_code) ? length(green_children) : first_code - 1
    return [
        _comment(root, index) for index in 1:last_leading
        if kind(green_children[index]) == K"Comment"
    ]
end

"""
The byte at which the first code of the file of `root` starts, that is the first token that
is not a comment, white space or a line break, or `nothing` if the file has none.
"""
function first_code_start(root::SyntaxNode)::NullableByte
    green_children = something(JS.children(root.raw), [])
    first_code = findfirst(_is_code, green_children)
    if isnothing(first_code)
        return nothing
    end
    return first(normalized_green_child_range(root, first_code))
end

"Whether a green child of a file is code: not a comment, white space or a line break."
_is_code(child)::Bool = !(kind(child) in KSet"Whitespace NewlineWs Comment")

"The `index`th green child of `root`, which is a comment, as a `Comment`."
function _comment(root::SyntaxNode, index::Int)::Comment
    range = normalized_green_child_range(root, index)
    return Comment(range, JS.view(root.source, range))
end

"Whether `text` has one of the `COPYRIGHT_MARKERS`, whatever its case."
function has_copyright_marker(text::AbstractString)::Bool
    lowered = lowercase(text)
    return any(marker -> occursin(marker, lowered), COPYRIGHT_MARKERS)
end

"""
Whether `text` has one of the company names `owners`, whatever the case of either. A name
only has to be part of the text: `Foobar` is in `Copyright 2025 Foobar Systems B.V.`.
"""
function names_owner(text::AbstractString, owners::AbstractVector{<:AbstractString})::Bool
    lowered = lowercase(text)
    return any(owner -> occursin(lowercase(owner), lowered), owners)
end

end # module CopyrightHelpers
