# PHOTON-STERILIZATION-001

This is the photon observation extension of the existing PUEIR Go verifier.
It promotes the already qualified PHOTON-002 implementation from the retained
CERN branch and preserves both original branch heads. Background function
learning is a separate lane.

## Admission boundary
`prepare.pl` binds the independently verified development archives to the
official file index, DOI, selection contract, selected-row digest, native
Haskell/C++ reference, and receipt manifest. The existing Go package adds
`--photon-admit` and `--photon-check` using the existing training policy
anchor, digest, bounded reader, exact rational parser, CRC/SHA and
length-prefixed stream conventions. PHN_ version 1 is a separate
observation type, not a quantum-circuit frame or membership in an unrelated
cellular training domain.

The verifier hard-rejects malformed inputs, missing required measurements,
duplicates, nondevelopment or reserved source identity, uncertified
collisions, inconsistent stage totals, out-of-selection measurements and
kinematical disagreement. It makes no decision based on the golden-ratio
window. Per-file selected rows are reconstructed in original entry order
and their archived TSV SHA-256 is checked. Independent numerical evaluation
is ROOT/Haskell/C++ plus Go; stored decimal pT-ratio consistency uses
rational arithmetic, while mass, energy and angles use the explicitly
bounded numerical comparison. This is not a physical energy-conservation
test or proof of a physical model.

## Record contract
Original selected export fields are byte-preserved. The typed export names
the detector-derived data versus prompt simulation, DOI, source URI,
published Adler32, source size, whole-source SHA-256 (NA), source status
PARTIAL_RANGE_VERIFIED, selected file digest, receipt digest/status,
run/luminosity/event/entry, certification, selected trigger and object
selection, recorded pT/eta/phi/energy uncertainties, cutBased, mass and pT
ratio, optional trigger85/isolation, simulation weight and truth-match
missingness, calibration qualification, expression digest and record digest.
Measured simulation weight is explicitly NA (the original unit count
weight is preserved in the raw row); true particle labels are never
invented. The original pT/eta/phi fields are reconstructed observables,
not original RAW detector waveforms. No full-file Adler32 verification is
claimed; the completed bounded HTTPS reads used validated content ranges.

The historical 250,000 scanned collision entries have aggregate ledgers
and selected row identities, not complete rejected-entry receipts.
The fresh 50,000 have ordered entry receipts with exact class
reconciliation. Counts for all 300,000 collision entries and 160,000 MC
entries reconcile; only the 2,364 selected records enter PHN_ frames.
The full source calibration/efficiency/fake/background/truth-matching
obligations remain unresolved. Status is DEVELOPMENT_KINEMATICS_ONLY,
not a calibrated training or physical-evidence verdict. No heldout data
are read, and the reserved URIs are rejected. Fresh-versus-holdout event
identity overlap is not examined because the holdout is sealed.

## Reproduce
```sh
make check-photon-sterilization PHOTON_OLD=/path/old-development-extract \
  PHOTON_FRESH=/path/fresh-gates-extract PHOTON_STERILE_OUT=/tmp/photon-first
make check-photon-sterilization PHOTON_OLD=/path/old-development-extract \
  PHOTON_FRESH=/path/fresh-gates-extract PHOTON_STERILE_OUT=/tmp/photon-second
cmp /tmp/photon-first/canonical.sha256 /tmp/photon-second/canonical.sha256
```
Requires the existing Go, C++17, GHC base, SBCL and core Perl toolchains.
The two archives are independently SHA-256 checked; the raw corpus and
restored cores are kept in the private evidence estate and not added to
GitHub. The synthetic negative-control corpus is separate from selected
observations. The existing BIO001 memory adapter stores the binary
readback and typed lineage, with two representative provenance-qualified
QA5 facts. It restores and rechecks all positive frames, not physical
truth or learned physics. Synthetic World Tick commitment is denied.
