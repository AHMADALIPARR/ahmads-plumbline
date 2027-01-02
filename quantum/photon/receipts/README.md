# PHOTON evidence gates (development only)

The thermodynamic and collective gate names are computational analogies. No
thermodynamic heat, entropy of the physical detector, plasma β or Debye length
is measured by this tool. Landauer's bound concerns physical erasure under
specified conditions; the count of filtered event records is not a measured
number of erased bits. The original stored events and source identities are
retained. A digest authenticates bytes against a trusted manifest; it cannot
recover omitted information or independently prove a detector calibration.

## Event accounting

For each file the stage counts must satisfy
`scanned >= certified >= triggered >= paired >= selected`. Their disjoint
rejection classes and selected rows must sum exactly to the scanned count.
The tool independently checks selected row counts, event identity uniqueness,
source/partition identity, data luminosity certification, stored photon
selection, mass region and rational pT-ratio agreement. Generator weights
are preserved as signed decimal rationals, with positive and absolute
negative subtotals reconciled exactly. Conditional effective sample size and
weighted window frequency are descriptive, not calibrated significance.

The fixed golden-ratio window is evaluated without rounding its center: for
`r²+r=1`, `δ=1/50`, `g(x)=x²+x−1`, an exact ratio q is inside when
`g(q−δ)<0<g(q+δ)`. A half-unit bound on each printed 12-decimal pT accounts
only for export rounding, not the detector response. Ambiguous classifications
are counted rather than silently admitted as in or out. The frozen primary
selection is unchanged; the gate never filters by closeness to r.

The source-locked `nanoaod.cpp` can be compiled unchanged, or a build-only
derivative emitted by `instrument.pl` may record all scanned entry IDs,
lumi/trigger/pair/mass stages and terminal classification. The gate checks
every receipt against the certified luminosity mask, internally derived
stage counts and selected event identity, and matches each selected mass
and count. Receipt metadata are not complete original rejected event
payloads. In the historical archive only selected event rows and cumulative
counters are available; receipt coverage is marked UNAVAILABLE, not PASS.

A new source requires an explicit pre-access manifest supplied as
`PHOTON_EXTENSION_MANIFEST` (URI, published Adler32, published file size).
The file must be in the existing official dataset index and not assigned
to the prior development or held-out files. Source-size/Adler metadata do not
constitute whole-file verification for a bounded range read. Partial
transport failure has no selected-event admission.

## Collective gate

All development file identities and all selected event identities must be
unique, and every file's accounting must reconcile. Any missing required
input, invalid ratio, non-certified collision, duplicate or budget overflow
causes nonzero exit and leaves only a partial report. Historical complete
cohorts may be described with their explicit information-retention boundary.
The gate uses zero tolerance for exact accounting and the original numerical
tolerance for reconstructed observables. It does not use a vote to overrule
a failed invariant or suppress a scientifically inconvenient event.

```sh
sh quantum/photon/receipts/check-gates.sh cert.tsv fresh-gate.tsv batch1 batch2
```

The current PHOTON-002 holdout remains sealed. Prompt Sherpa alone omits
background components and calibration/efficiency uncertainties. Even when
these computational gates pass, physical inference remains WITHHELD until a
complete frozen background, nuisance model and calibrated independent test
are qualified. No WORM authority, external writes or new dependencies.

For a complete local qualification, run `qualify.sh CERT.tsv NEW_OUTDIR
VALIDATION_BIN HASKELL_BIN CPP_BIN BATCH_DIR...` with the existing independently
built validation and kinematic executables. It creates immutable-input copies,
runs the original native validation and parity checks on every supplied batch,
then publishes a gate report only after both accounting and numerical checks
succeed. The executable hashes are recorded. This is not a calibrated
detector or physical discovery gate.
