using InteractiveUtils
using JuliaCheck: Analysis

"""
Prints table of all rules (ID, linked to its page in docs/rules, and synopsis) in Markdown format.
"""
function rules()::Nothing
    available_checks = map(c -> c(), subtypes(Analysis.AbstractCheck))
    for check in available_checks
        id = Analysis.id(check)
        print("|[`$id`](docs/rules/$id.md)|$(Analysis.synopsis(check))|\n")
    end
    return nothing
end

rules()
