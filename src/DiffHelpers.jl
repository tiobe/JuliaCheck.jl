"""
The lines that a diff changes, and the findings that are on them.
"""
module DiffHelpers

export ChangedLines,
    changed_lines,
    is_on_changed_lines,
    repository_path

"The lines that a diff adds or changes, for each file."
const ChangedLines = Dict{String, Vector{UnitRange{Int}}}

"The header of a hunk of a diff: the first line and the number of lines in the new file."
const HUNK_HEADER = r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@"

"The path of a file as git and GitHub know it: relative to `root`, with `/` as separator."
function repository_path(filename::AbstractString, root::AbstractString)::String
    return replace(relpath(abspath(filename), abspath(root)), '\\' => '/')
end

"""
The lines that a diff adds or changes, for each file, as `git diff --unified=0` writes it.
A hunk that only removes lines has no line in the new file, and a file that is removed has
no entry.
"""
function changed_lines(diff::AbstractString)::ChangedLines
    changes = Dict{String, Vector{UnitRange{Int}}}()
    path = nothing
    for line in eachline(IOBuffer(diff))
        if startswith(line, "+++ ")
            name = rstrip(line[5:end], '\t')
            path = startswith(name, "b/") ? String(name[3:end]) : nothing
        elseif !isnothing(path) && startswith(line, "@@")
            hunk = match(HUNK_HEADER, line)
            isnothing(hunk) && continue
            first_line = parse(Int, hunk[1])
            count = isnothing(hunk[2]) ? 1 : parse(Int, hunk[2])
            count == 0 && continue
            last_line = first_line + count - 1
            push!(get!(changes, path, UnitRange{Int}[]), first_line:last_line)
        end
    end
    return changes
end

"Whether the `line` of the file at `path`, relative to the repository, is a changed one."
function is_on_changed_lines(path::AbstractString, line::Int, changes::ChangedLines)::Bool
    return any(range -> line in range, get(changes, path, UnitRange{Int}[]))
end

end # module DiffHelpers
