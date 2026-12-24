"""
The lines that a diff changes, and the findings that are on them.
"""
module DiffHelpers

export changed_lines,
    ChangedLines,
    is_on_changed_lines,
    repository_path

"The lines that a diff adds or changes, for each file."
const ChangedLines = Dict{String, Vector{UnitRange{Int}}}

"The header of a hunk of a diff: the first line and the number of lines in the new file."
const HUNK_HEADER = r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@"m

"The path of a file as git and GitHub know it: relative to `root`, with `/` as separator."
function repository_path(filename::AbstractString, root::AbstractString)::String
    return replace(relpath(abspath(filename), abspath(root)), '\\' => '/')
end

"The ranges of lines of the new file that the hunks of the part of a diff add or change."
function _hunk_ranges(part::AbstractString)::Vector{UnitRange{Int}}
    ranges = map(eachmatch(HUNK_HEADER, part)) do hunk
        first_line = parse(Int, hunk[1])
        count = isnothing(hunk[2]) ? 1 : parse(Int, hunk[2])
        return first_line:(first_line + count - 1)
    end
    return filter(!isempty, ranges)
end

"""
The lines that a diff adds or changes, for each file, as `git diff --unified=0` writes it.
A hunk that only removes lines has no line in the new file, and a file that is removed has
no entry.
"""
function changed_lines(diff::AbstractString)::ChangedLines
    # Each part starts with the name of a new file, after what comes before the first one.
    parts = Iterators.drop(split(diff, r"^\+\+\+ "m), 1)
    files = map(parts) do part
        name = rstrip(first(eachsplit(part, '\n')), ['\t', '\r'])
        return (name, _hunk_ranges(part))
    end
    return ChangedLines(
        String(chopprefix(name, "b/")) => ranges
        for (name, ranges) in files if startswith(name, "b/") && !isempty(ranges))
end

"Whether the `line` of the file at `path`, relative to the repository, is a changed one."
function is_on_changed_lines(path::AbstractString, line::Int, changes::ChangedLines)::Bool
    return any(range -> line in range, get(changes, path, UnitRange{Int}[]))
end

end # module DiffHelpers
