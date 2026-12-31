# Tier 4 — Episodic memory

Native Common Lisp storage for conversations, decisions, evidence, outcomes and lessons. The existing SBCL/QA5 world and the original C99 SHA-256 implementation are reused.

| Operation | Native Lisp |
|---|---|
| Construct / export episode | `make-episode`, `episode-to-alist` |
| Store / identify | `record-episode`, `episode-seal`, `episode-content-digest` |
| Trust-weighted recall | `recall`, `recall-by-agent`, `recall-by-action` |
| Summarize | `lessons-learned` |
| Retain / retire | `worm-seal`, `purge-expired` |
| Persistent instance | `get-episodic-memory`, `memory-snapshot` |

Trust is exact rational arithmetic. For an unsealed episode with timestamp t and clock u >= t:

`T_eff(u) = max(0, T0 - (u-t)/72000)`

A verified seal preserves T0. The default recall threshold is 7/10; agent recall ranks by effective trust divided by `1 + (u-t)/3600`. Ties retain insertion order. Action recall uses insertion order. The original lesson summary uses the top ten agent episodes and a mean rounded to thousandths.

The rolling capacity is 10,000. Duplicate IDs are rejected. Eviction chooses the lowest effective trust unsealed entry (oldest on ties); when every slot is sealed, recording fails closed rather than exceeding capacity. Indexes are keyed by episode ID, not shifting vector offsets. Returned records and data are copied. Evidence and metadata are bounded data, with string-key maps represented as lists of two-element entries in canonical key order. Clocks can be explicitly supplied for deterministic replay; a clock before an episode is rejected.

The original four-field SHA-256 fingerprint remains available for compatibility. It is **not** a WORM admission. The separate content digest binds all nine immutable data fields in a length-prefixed UTF-8 encoding, including evidence, trust, timestamp and metadata. Sealing requires the episode's content digest in a committed record of an independently anchored replay of the existing ATS registry; a supplied Boolean or self-generated fingerprint cannot seal an episode. Sealed status cannot be imported through the constructor or ordinary recording.

`worm-seal` consumes a trusted host-provided registry-status artifact and expected digest, serial and epoch; it does not create an authorization or a second registry. The native gate exercises a synthetic episode against the original ATS issue/commit and independently generated Lisp/Haskell evidence. Production receipt provisioning and cross-process atomic world publication remain a host responsibility. Recall does not admit the episode into QA5's authoritative facts.

`make check-trust-episodic-memory EPISODIC_OUT=/tmp/episodic-new`

The supplied executable model has no arbitrary reinforcement operation; no new automatic trust-increasing policy is introduced.

The adjacent `runtime/orchestrator/memory/` engine has a distinct responsibility: it induces elementary cellular rules and predicts transitions from observed cell states. Tier 4 stores decision and conversation episodes with trust, provenance and retention. It does not implement another cellular transition or induction kernel. Both namespaces can coexist in the same Lisp image.
