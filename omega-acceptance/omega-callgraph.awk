#!/usr/bin/awk -f
# Call-graph extraction for the Omega modules.
# Prints "caller -> callee" for top-level functions defined in
# FILE, where callee is one of the names in NAMESFILE (one
# name per line, the full list of top-level names across the
# Omega modules). A caller calls a callee when the callee's
# name appears as a whole word in the caller's body span
# (comments and "..." strings stripped, header lines and
# multi-clause headers excluded). Local where/let helpers are
# not top-level names, so they do not appear as callees.
# Usage: awk -v NAMESFILE=names.txt -f omega-callgraph.awk FILE.hs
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
function isdef(line,   code, name, colpos, eqpos) {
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
    colpos = index(code, "::")
    if (colpos > 0) {
        eqpos = index(code, "=")
        if (eqpos == 0 || colpos < eqpos) return ""
    }
    return name
}
BEGIN {
    nn = 0
    while ((getline nm < NAMESFILE) > 0) {
        if (nm != "") names[++nn] = nm
    }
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
        caller = defs[k]
        # collect body text (skip header lines: lines starting
        # with the caller name at col 0)
        body = ""
        for (i = start + 1; i <= end; i++) {
            if (lines[i] ~ ("^" caller "([ \t(]|$)")) continue
            body = body "\n" strip(lines[i])
        }
        for (j = 1; j <= nn; j++) {
            callee = names[j]
            if (callee == caller) continue
            if (match(body, "(^|[^A-Za-z0-9_'])" callee "([^A-Za-z0-9_']|$)")) {
                printf "%s -> %s\n", caller, callee
            }
        }
    }
}
