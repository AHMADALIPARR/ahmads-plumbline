# Marlborg WORM source recovery

Pinned upstream: https://github.com/SNAPKITTYWEST/marlborg-worm/tree/abfe56b2e9c0939cee1545df8eb6f56d73eefb2f
Git tree: 767e081bf98a87e2808cc39fb088276e1b1e7047.

Original subtree contains all 59 tracked files byte-for-byte, including both images, source, test fixtures and original proprietary LICENSE. Import authorized by the rights holder; no relicensing, no broader grant, no production or runtime activation. build.lisp's MIT metadata conflicts with root LICENSE; leave original metadata unchanged.

This is an isolated recovery, not a verified cryptographic VM. Plumbline's existing native hash integrity chain is the integration boundary; do not add OpenSSL or substitute Marlborg's unqualified original encryption functions. The historical native audit observed a Lisp primitive load failure, a quantum Lisp binding error, unqualified original SHA3, and a C socket portability issue. The separate exact derivative experiments did not qualify the original VM. Lean obligations, Rust, Janet, hardware, socket and quantum backends remain independent. No claim of real WORM enforcement, cryptographic security, or completed self-modification.

Verify from the repository root with `sh archive/upstream/marlborg-worm/verify-source.sh`. No runtime dependencies or modifications to existing Plumbline source.
