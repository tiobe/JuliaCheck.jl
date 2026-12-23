module MissingCopyrightNotice

using ...CopyrightHelpers: first_code_start
using ...CopyrightHelpers: has_copyright_marker
using ...CopyrightHelpers: leading_comments
using ...CopyrightHelpers: names_owner
using ...CopyrightHelpers: read_company_names
using JuliaSyntax: SourceFile, source_location
using ...LineHelpers: trimmed_line_range
using ...Properties: is_root_node

include("_common.jl")

"""
The check has two options, which name the owners of the copyright that it accepts:
`company`, one name, and `company_file`, the path of a file with one name on each line.
Both can be used, and then every name of both is accepted. Without a name the check does
nothing, because the owner is not for JuliaCheck to decide. Set them from the command line
with `--option missing-copyright-notice:company="Foobar Systems B.V."`, or with
`--enable` and the same setting, which checks only this rule.

The file is read once, when the check is created, so a file that is missing, cannot be read
or has no names is an error before the first file is checked.
"""
struct Check <: Analysis.AbstractCheck
    company::String
    company_file::String
    owners::Vector{String}

    function Check(; company::String="", company_file::String="")
        from_option = isempty(company) ? String[] : [_company_name(company)]
        from_file = isempty(company_file) ? String[] : _company_file_names(company_file)
        return new(company, company_file, unique(vcat(from_option, from_file)))
    end
end

"The name of the owner that `company` gives, without the white space around it."
function _company_name(company::String)::String
    if isempty(strip(company))
        throw(ArgumentError("company must not be blank."))
    end
    return strip(company)
end

"The names in the file `company_file`, which has to have at least one."
function _company_file_names(company_file::String)::Vector{String}
    names = read_company_names(company_file)
    if isempty(names)
        throw(ArgumentError("company_file '$company_file' has no company names."))
    end
    return names
end

Analysis.id(::Check) = "missing-copyright-notice"
Analysis.severity(::Check) = 2
Analysis.options(::Type{Check}) = (company=String, company_file=String)
Analysis.path_options(::Type{Check}) = (:company_file,)
Analysis.synopsis(::Check) = "Missing copyright notice"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    if !isempty(this.owners)
        register_syntaxnode_action(ctxt, is_root_node, n -> _check(this, ctxt, n))
    end
    return nothing
end

"The names of the owners as one sentence: `'A'`, `'A' or 'B'`, `'A', 'B' or 'C'`."
function _names_text(owners::Vector{String})::String
    quoted = ["'$owner'" for owner in owners]
    return length(quoted) == 1 ? only(quoted) :
        join(quoted[1:end-1], ", ") * " or " * quoted[end]
end

"""
Report a file whose leading comments, as one text, have no copyright marker or no name of
an owner. A file with no code and no comment is not reported: there is nothing to protect
and no place to put the report. The report is on the first line of the first comment, or
on the first line of the code if the file does not start with a comment.
"""
function _check(this::Check, ctxt::AnalysisContext, root::SyntaxNode)::Nothing
    source = root.source
    comments = leading_comments(root)
    if isempty(comments)
        code_start = first_code_start(root)
        isnothing(code_start) && return nothing
        _report(ctxt, this, source, code_start,
            "The file does not start with a comment, so it has no copyright notice.")
        return nothing
    end

    text = join((comment.text for comment in comments), "\n")
    if !has_copyright_marker(text)
        _report(ctxt, this, source, first(first(comments).range),
            "The comments at the start of the file have no copyright notice: it " *
            "needs '©', '(C)' or 'Copyright', and one owner out of " *
            _names_text(this.owners) * ".")
    elseif !names_owner(text, this.owners)
        marked = findfirst(c -> has_copyright_marker(c.text), comments)
        start = first(comments[something(marked, 1)].range)
        _report(ctxt, this, source, start,
            "The copyright notice does not name its owner: it needs " *
            _names_text(this.owners) * ".")
    end
    return nothing
end

"Report on the line of byte `position`, from its first character to its last."
function _report(
        ctxt::AnalysisContext, this::Check, source::SourceFile, position::Int,
        message::String
    )::Nothing
    line, _ = source_location(source, position)
    range = trimmed_line_range(source, line)
    report_violation(ctxt, this, source_location(source, first(range)), range, message)
    return nothing
end

end # module MissingCopyrightNotice
