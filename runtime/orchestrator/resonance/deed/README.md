# Funtan trust deed contract

| Layer | Entry point |
|---|---|
| Canonical rules | `deed-spec.lisp` |
| Native C99 enforcement | `deed_admit` in `deed.c` |
| Independent base-only Haskell | `DeedValidator.hs` |
| Integrity | Existing C99 and Haskell SHA-256 implementations |
| Reproduction | `make check-deed-contract DEED_OUT=/tmp/deed-check-new` |

The supplied DSL's rule values are preserved. Trust uses integer millionths; the minimum is 10,000 and the issuer threshold 1,000,000. Expiration is strictly greater than the caller's trusted time. Only active deeds can act. Registration and revocation additionally require issuer clearance. Restricted actions override allowed actions, globally blocked actions cannot occur in an allowed list, and an action absent from the allowed list is denied.

The seal covers all seven named fields. The v1 transport encodes the domain tag `FUNTAN-DEED-1.0`, agent, trust millionths, expiry, status, escalation authority, then counted allowed and restricted lists as decimal byte-length-prefixed ASCII fields. A SHA-256 digest is exactly 64 hexadecimal characters. Lists are bounded to 32 distinct ASCII identifiers of 1–63 bytes; the parser bounds source bytes to 8192 and rejects malformed, duplicate, missing, or unknown fields. This is a bounded transport contract, not a historical Rust wire-format claim.

`deed_admit` independently checks the expected policy digest, parses the canonical Lisp data without evaluation, validates the seal against the current deed digest from the trusted caller, then evaluates the action predicate. Neither digest is authority merely because it matches data supplied by an untrusted agent. A trusted registry and authenticated time must be provided at the execution boundary. This module does not implement registry issuance, a durable journal, an ATS capability, or mandatory admission on every existing scheduler entry point. No Funtan Rust adapter was present in the pinned Plumbline tree; existing historical Rust semantic references are unchanged.

The C99 runtime links the native module; the independent Haskell reference parses the same DSL and computes the same canonical digest and decisions. The qualification gate uses pinned synthetic registry anchors and tests the authorization predicate, not live production authority.
