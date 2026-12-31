# Lease-bound Plasma Gate

| Layer | Existing implementation |
|---|---|
| Deed specification | `../deed/deed-spec.lisp` |
| Deed admission | `deed_admit` |
| Independent mathematical predicates | `DeedValidator.hs`, `GenerationReference.hs` |
| Linear authority and registry | `research/plumbline-005/authority/Authority.dats`, `Journal.hs`, `transaction.c` |
| Cellular execution | `generation_impl` (original rule table and scheduler) |
| Journal publication | Existing ATS transaction and signed orchestrator generation event |

A host issues one existing ATS serial per configured worker slot. The immutable lease payload binds the registry, serial, epoch, worker slot, lease expiry, policy digest, current deed digest, and generation scope. The scope comprises hashes of the initial lattice, independent expected next lattice, and existing generation configuration (including generation number, rule table and cooling certificate). C99 and base-only Haskell produce byte-identical lease evidence independently. The actual table-block operation requires `compute`, `memory`, and `verify` actions; these are capability names, not identities.

The trusted host executes the existing ATS issuance and transaction executable, then the C99 scheduler stages the generation. After actual entropy and reference checks, the host revalidates the current deed, current time, scope and epoch and consumes each existing serial. It replays the persistent authority journal and verifies every consumed serial before the controller appends its signed generation event. The adjacent signed lease-commit record binds the scope digest, worker count, and SHA-256 of the replayed registry status; replay checks its linkage to the following generation. Denial before issuance leaves the generation untouched. Denial after execution leaves the caller output and generation count unchanged; live authority is cancelled using the existing registry. Committed serials cannot be revived.

`make check-plasma-leases PLASMA_OUT=/tmp/plasma-new`

The checked host is a bounded experiment using synthetic authenticated deed anchors and trusted clock inputs. The prior raw cellular API remains the independent computational reference. The gated entry point is internal to the trusted host, not a capability workers may invoke. The host process uses the existing POSIX persistent ATS boundary; the computational core remains C99 without file or network I/O.

The existing registry publishes one transaction at a time. Multi-worker batch atomicity and crash-consistent publication of a persistent cellular world with an independently anchored journal are not established. A crash between lease consumption and generation publication may burn a lease, not authorize replay. No second authority registry, policy weakening, or production seal is introduced.
