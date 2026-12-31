;; INVALID: an (eval ...) form -- untrusted input must never be evaluated.
(symbol S001)
(eval (print "pwned"))
(semantics S001 unassigned)
