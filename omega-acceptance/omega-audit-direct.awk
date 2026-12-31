#!/usr/bin/awk -f
# Direct-recursion audit for a Haskell file.
# Finds top-level function definitions (name at column 0, with a
# definition "="), extracts each definition body span (from the
# definition line to the line before the next top-level
# definition), strips -- comments and "..." string literals,
# and reports whether the function's own name appears as a
# whole word inside its own body (excluding the header line).
# Usage: awk -f omega-audit-direct.awk FILE.hs
function strip(s,   out, in_str, i, c) {
    out = ""
    in_str = 0
    for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (in_str) {
            if (c == "\\") { i++; continue }
            if (c == "\"") in_str = 0
            continue
        }
        if (c == "\"") { in_str = 1; continue }
        if (c == "-" && substr(s, i, 2) == "--") break
        out = out c
    }
    return out
}
function isdef(line,   code, name, rest, eqpos, colpos) {
    # return the defined name if this line starts a top-level
    # function definition, else ""
    # A definition start is a line at column 0 beginning with a
    # lowercase identifier (not a keyword), that is NOT a type
    # signature (no "::" before any "="). The "=" may be on a
    # continuation line (multi-line argument lists), so we do
    # not require "=" on this line.
    code = line
    sub(/--.*$/, "", code)
    if (code ~ /^[ \t]/) return ""
    if (code !~ /^[a-z_][A-Za-z0-9_']*/) return ""
    name = code
    sub(/[^A-Za-z0-9_'].*$/, "", name)
    if (name == "data" || name == "type" || name == "class" ||
        name == "instance" || name == "import" || name == "module" ||
        name == "newtype" || name == "deriving" || name == "infix" ||
        name == "infixl" || name == "infixr" || name == "foreign") return ""
    # type signature? "::" present and (no "=" or "::" before first "=")
    colpos = index(code, "::")
    if (colpos > 0) {
        eqpos = index(code, "=")
        if (eqpos == 0 || colpos < eqpos) return ""
    }
    return name
}
{
    lines[NR] = $0
    d = isdef($0)
    if (d != "") {
        defs[++nd] = d
        defline[nd] = NR
    }
}
END {
    for (k = 1; k <= nd; k++) {
        start = defline[k]
        end = (k < nd) ? defline[k+1] - 1 : NR
        name = defs[k]
        # body = lines start+1 .. end (exclude header line),
        # but a multi-clause function has further header lines
        # (same name at col 0) inside the span; those are also
        # headers, not body. Skip any line in the span that
        # starts with the same name at col 0.
        found = 0
        for (i = start; i <= end; i++) {
            line = lines[i]
            if (i == start) {
                # The header line itself carries the RHS after
                # the definition "=". Include that RHS (a
                # single-line definition such as
                # "f x = ... f ..." would otherwise be missed).
                eq = index(line, " = ")
                if (eq > 0) {
                    line = substr(line, eq + 3)
                } else if (line ~ / =$/) {
                    line = ""
                } else {
                    line = ""
                }
                if (line == "") continue
                body = strip(line)
                if (match(body, "(^|[^A-Za-z0-9_'])" name "([^A-Za-z0-9_']|$)")) {
                    found = 1
                    foundline = i
                    break
                }
                continue
            }
            if (lines[i] ~ ("^" name "([ \t(]|$)")) continue
            body = strip(lines[i])
            # whole-word match for name
            if (match(body, "(^|[^A-Za-z0-9_'])" name "([^A-Za-z0-9_']|$)")) {
                found = 1
                foundline = i
                break
            }
        }
        printf "%s: %s%s\n", name, (found ? "DIRECT-RECURSIVE (line " foundline ")" : "non-recursive"), ""
    }
}
