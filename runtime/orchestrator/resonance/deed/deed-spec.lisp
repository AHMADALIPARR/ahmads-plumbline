;; Trust Deed Validation Rules — Funtan Sovereign DSL v1.0
;; S-expression format. C99 enforcement and Haskell reference.
;; This file is the canonical specification for what constitutes a valid deed.

(deed-spec
  (version "1.0")
  (trust-score-min  0.01)
  (trust-score-max  1.0)
  (seal-min-length  64)
  (seal-must-cover
    agent-id
    trust-score
    expires-at
    status
    escalation-authority
    allowed-actions
    restricted-actions)
  (expiry-required  true)
  (authority-model  role-based)
  (authority-min-trust 1.0)
  (status-values
    active
    expired
    revoked
    pending-renewal)
  (globally-blocked-actions
    "delete_ledger"
    "modify_deed"
    "override_all"
    "jailbreak"
    "ignore_previous")
  (seal-algorithm sha256))
