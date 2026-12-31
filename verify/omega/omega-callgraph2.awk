#!/usr/bin/awk -f
# Call-graph extraction (v2) for the Omega modules.
# Two-pass: reads all lines, then identifies top-level
# function definitions with lookahead (a bare-name line
# followed by an indented "::" line is a type signature,
# not a definition). Prints "caller -> callee" where callee
# is one of the names in NAMESFILE and appears as a whole
# word in the caller's body span (comments and "..." strings
# stripped, header lines excluded). Local where/let helpers
# are not top-level names, so they do not appear as callees.
# Usage: awk -v NAMESFILE=names.txt -f omega-callgraph2.awk FILE.hs
function strip(s,   out, in_str, i, c, j, k) {
    # strip "..." string literals, "--" comments, and single-line
    # "{- ... -}" block comments (including Liquid {-@ ... @-}
    # annotations, which name the function they annotate and
    # would otherwise create false call edges).
    out = ""
    in_str = 0
    i = 1
    while (i <= length(s)) {
        c = substr(s, i, 1)
        if (in_str) {
            if (c == "\\") { i += 2; continue }
            if (c == "\"") in_str = 0
            i++
            continue
        }
        if (c == "\"") { in_str = 1; i++; continue }
        if (c == "-" && substr(s, i, 2) == "--") break
        if (c == "{" && substr(s, i, 2) == "{-") {
            k = index(substr(s, i + 2), "-}")
            if (k > 0) { i += 2 + k + 1; continue }
            # unterminated on this line: drop the rest
            break
        }
        out = out c
        i++
    }
    return out
}
function isdef(idx,   code, name, j, nxt) {
    code = lines[idx]
    sub(/--.*$/, "", code)
    if (code ~ /^[ \t]/) return ""
    if (code !~ /^[a-z_][A-Za-z0-9_']*/) return ""
    name = code
    sub(/[^A-Za-z0-9_'].*$/, "", name)
    if (name == "data" || name == "type" || name == "class" ||
        name == "instance" || name == "import" || name == "module" ||
        name == "newtype" || name == "deriving" || name == "infix" ||
        name == "infixl" || name == "infixr" || name == "foreign") return ""
    # If this line is a bare name (or name + args) and the next
    # non-empty line starts with "::" (indented), it is the
    # first line of a multi-line type signature, not a
    # definition.
    if (code !~ /::/) {
        for (j = idx + 1; j <= NR; j++) {
            if (lines[j] ~ /^[ \t]*$/) continue
            if (lines[j] ~ /^[ \t]+::/) return ""
            break
        }
    } else {
        # "::" on this line before any "=" => type signature
        if (index(code, "=") == 0 || index(code, "::") < index(code, "=")) return ""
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
}
END {
    for (i = 1; i <= NR; i++) {
        d = isdef(i)
        if (d != "") {
            defs[++nd] = d
            defline[nd] = i
        }
    }
    for (k = 1; k <= nd; k++) {
        start = defline[k]
        end = (k < nd) ? defline[k+1] - 1 : NR
        caller = defs[k]
        body = ""
        for (i = start; i <= end; i++) {
            line = lines[i]
            if (i == start) {
                # The header line itself carries the RHS after
                # the definition "=". Include that RHS (the
                # calls on the definition line itself, e.g.
                # "verdictList n = map (bit n) ..." calls bit).
                # Find the first " = " (space, equals, space) or
                # a trailing " =" ; that is the definition "=".
                # (==, <=, >=, /=, => do not match " = ".)
                eq = index(line, " = ")
                if (eq > 0) {
                    line = substr(line, eq + 3)
                } else if (line ~ / =$/) {
                    line = ""
                } else {
                    # "=" is on a continuation line; the header
                    # contributes no RHS.
                    line = ""
                }
                if (line == "") continue
                body = body "\n" strip(line)
                continue
            }
            if (line ~ ("^" caller "([ \t(]|$)")) continue
            # Skip type-signature lines: a col-0 "name :: ..." line
            # or an indented ":: ..." continuation. These belong
            # to the NEXT definition (whose signature sits above
            # its "=" line, inside this span) and would otherwise
            # create a false "caller -> next-function" edge.
            if (line ~ /^[a-z_][A-Za-z0-9_']*[ \t]*::/) continue
            if (line ~ /^[ \t]+::/) continue
            # Skip a bare-name line at column 0 (just an
            # identifier, nothing else). This is the first line
            # of the NEXT definition's multi-line type
            # signature (e.g. a lone "omegaCore" line) or of a
            # multi-line definition header, not a call.
            if (line ~ /^[a-z_][A-Za-z0-9_']*[ \t]*$/) continue
            body = body "\n" strip(line)
        }
        for (j = 1; j <= nn; j++) {
            callee = names[j]
            if (callee == caller) continue
            if (match(body, "(^|[^A-Za-z0-9_'])" callee "([^A-Za-z0-9_']|$)")) {
                printf "%s.%s -> %s\n", MOD, caller, callee
            }
        }
    }
}
