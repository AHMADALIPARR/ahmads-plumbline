# Photon kinematics and exact resonance reference

```text
CERN CMS selected CSV     ATLAS HEPData histogram / limits
          |                            |
    Haskell / C++                 schema extraction
          |                            |
    independent kinematics       provenance + bin checks
          |                            |
          +---------- evidence --------+
                           |
              OmegaResonance exact TRS
              (no physical mapping asserted)
```

| Quantity | Definition |
|---|---|
| Massless energy | E = pT cosh(eta) |
| Pair invariant mass squared | 2 pT1 pT2 [cosh(eta1−eta2)−cos(phi1−phi2)] |
| Opening angle | cos(theta) = p1 dot p2 / (E1 E2) |
| Energy ratio | min(E1,E2)/max(E1,E2), dimensionless |
| TRS | A phi + B; phi² = phi + 1; A = 872/5; B = 534/5 |
| Galois norm | −A² + AB + B² = −1916/5 |

The Haskell implementation uses a stable half-angle expression for pair mass.
C++ independently sums Cartesian massless four-vectors, then calculates their
Minkowski norm. Numerical parity requires relative error at most 1e−9 with
absolute floor 1e−9. The published masses are reconstructed values from a
selected educational sample, not independent detector calibration. The
conditional rounding enclosure assumes independent round-to-nearest at the
printed decimal precision; it is not detector resolution.

```sh
sh quantum/photon/check.sh /tmp/photon-replay
```

Native dependencies: base-only GHC, C++17, POSIX shell, awk, jq and sha256sum.
The output directory must not already exist. The three original resonance
files are source-locked; `OmegaResonance` supplies all exact field arithmetic,
`ResonanceVerify.hs` supplies its existing independent reference;
`resonance.clj` is preserved, not executed without its original SICMUtils
dependency. There is no conversion of TRS into an energy, length or frequency.

## Data provenance

- [CMS record 5209](https://opendata.cern.ch/record/5209): CC0 source CSV, 10 selected candidates in 120–130 GeV; unsuitable for a full physics analysis.
- [ATLAS measured invariant mass](https://doi.org/10.17182/hepdata.100161.v2/t11): CC0 1 GeV bins in the signal region, 139 fb^-1, 13 TeV.
- [ATLAS upper limits](https://doi.org/10.17182/hepdata.100161.v2/t1): CC0 observed/expected narrow spin-0 resonance cross-section limits, 95% CL.
- [CMS DoubleEG NanoAOD](https://doi.org/10.7483/OPENDATA.CMS.NNTS.OX28): metadata/file index recovered, 86 ROOT files; certified-run mask, photon selection and native ROOT streaming have not been executed.
- [ATLAS calorimeter simulation](https://opendata.cern.ch/record/15012): metadata recovered; simulated voxel showers are not real collision events.

The original JSON tables and CSV are saved under `fixtures/` and their SHA-256
identities are checked on every replay. CERN's published Adler-32 matches the
downloaded CSV. The aggregate datasets validate ingestion of bins and limits,
not an independent event-level replication. The target data have been viewed
for schema validation; a subsequent physical hypothesis must be pinned on a
distinct development/holdout partition before fitting. Neither statistical
significance, a background model, nor a TRS physical mapping is claimed.

[Dataset ledger](../../evidence/photon/datasets.tsv) |
[Contracts](../../evidence/photon/predictions.tsv) |
[Native results](../../evidence/photon/results.txt) |
[Event observations](../../evidence/photon/observations.tsv) |
[CMS ROOT file index](../../evidence/photon/cms30554-index.tsv)
