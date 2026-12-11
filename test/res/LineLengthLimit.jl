module LineLengthLimit

# Comments count as lines too; a line of exactly 92 characters is fine.
# ------------------------------------------------------------------------------------------
# -------------------------------------------------------------------------------------------

const AT_THE_LIMIT = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const ONE_TOO_MANY = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"

# Characters are counted, not bytes: 92 characters in 182 bytes is fine, 93 is not.
# éééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééé
# ééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééé
# ∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈∈ ééééééééééééééééééééééééééééééééééééééééééééééééééé

"""
Docstrings and multi-line strings count as well:
dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
"""
const DOCUMENTED = 1

const MULTILINE = """
mmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmmm
"""

# No exemptions: https://example.com/uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
const TRAILING_COMMENT = 1                                                            # the code is short but the line is not

end # module LineLengthLimit
