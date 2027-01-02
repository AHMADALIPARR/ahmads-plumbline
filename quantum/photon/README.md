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
- [CMS DoubleEG NanoAOD](https://doi.org/10.7483/OPENDATA.CMS.NNTS.OX28): metadata/file index recovered, 86 ROOT files; certified-run mask, photon selection and native ROOT streaming exercised in PHOTON-002 below.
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

## PHOTON-002: dimensionless resonance validation

The proposed window uses the existing exact quadratic-field arithmetic:
r = phi − 1, r² + r = 1, with q = min(pT1,pT2)/max(pT1,pT2).
The primary window is |q − r| < 0.02. The algebra determines the candidate
center, not a physical mechanism. The window, selection and original file
assignment are frozen in the preregistration.

```sh
sh quantum/photon/check-validation.sh /tmp/photon-development
```

ROOT 6.36.04 decodes native NanoAOD; XRootD 5.5.3 is available but direct
XRootD and native HTTPS failed DNS in the recorded environment. The fallback
reads validated HTTPS ranges from the official CERN endpoint with a 128 MiB
per-file budget. The default gate acquires and analyzes development only.
It requires GHC, C++17, ROOT, libcurl, jq and standard shell tools.

| Frozen selection | Requirement |
|---|---|
| Data | CMS 30554, certified 2016 luminosity intervals |
| Prompt simulation | CMS 34121, Sherpa MGG ≥ 80 GeV |
| Trigger | HLT_DoublePhoton60 |
| Photons | two highest-pT passing; each pT ≥ 75 GeV, abs(eta) < 2.5 outside ECAL gap |
| Identification | cutBased ≥ 2; electron veto; stored energy uncertainty |
| Pair mass | 150 ≤ m(gg) < 500 GeV |
| Controls | fixed off-target windows, trigger85, pT categories, opposite energy-error perturbation |

The initial development collision result is permanently retained: 0/3 window
matches in 50,000 entries. The extension selects the next four lexicographic
files after the reserved holdout, retaining identical cuts and entry bounds.
Prompt Sherpa is not a complete Standard Model prediction: jet misidentification,
efficiency weights, pileup, energy-scale/smearing and their uncertainties remain
unqualified. The conditional binomial power table assumes a known prompt
fraction and independent events; it is not a calibrated discovery test.
ATLAS mass bins and limits lack event-level q, so no independent q replication
is credited.

The acquired holdout event bytes and selected identity hashes are retained
externally; no candidate-window analysis is performed. Hashes bind the files
but do not establish confidentiality or independently prove noninspection.

[Preregistration](../../evidence/photon/validation/preregistration.tsv) |
[Development extension](../../evidence/photon/validation/development-extension.tsv) |
[Analysis contract](../../evidence/photon/validation/analysis-contract.tsv) |
[Execution ledger](../../evidence/photon/validation/execution.tsv) |
[Holdout integrity](../../evidence/photon/validation/holdout-integrity.tsv)

| Development result | Real CMS | Prompt Sherpa MC |
|---|---:|---:|
| Entries scanned | 250,000 | 160,000 |
| Selected | 34 | 2,318 |
| Primary-window fraction | 0/34 | 2.8625% weighted |
| Descriptive uncertainty | Wilson 95%: 0–10.1515% | SE 0.3544 percentage points |

All ten development acquisitions completed; ROOT/Haskell matched 4,704/4,704
comparisons and independent C++/Haskell matched 11,760/11,760. The restored
development archive reproduced all 92 hashed files and both pooled analyses
and power output. Under the idealized known-prompt-fraction model, 600 selected
events give about 81.1% power for a +2 percentage-point excess.
Actual power and significance remain withheld.

[Batch acquisition](../../evidence/photon/validation/development-acquisition.tsv) |
[Real development](../../evidence/photon/validation/CMS30554-development-analysis.tsv) |
[Prompt MC development](../../evidence/photon/validation/CMS34121-development-analysis.tsv) |
[Conditional power](../../evidence/photon/validation/power-planning.tsv)
