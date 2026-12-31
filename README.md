# Ahmad's Plumbline

**V1 development tree** | Persistent symbolic computation · native array algebra · machine-checked semantic specifications

**Maintainers:** Ahmad Ali Parr, Jessica Westerhoff, SnapKitty Research Lab.
**License:** [SnapKitty Opaque](LICENSE) or [AGPL v3](LICENSE-AGPL-3.0.txt).

![Wormhole spatial geometry](docs/svg/wormhole-geometry.svg)
![Qubit entanglement circuit](docs/svg/qubit-entanglement.svg)

## Computational architecture

```mermaid
flowchart TD
    X["Symbolic expression"] --> K["Kernel: logic, knowledge, calculus"]
    K --> P["Compiler: PUEIR and Omega"]
    P --> A["Array / quantum backends"]
    K --> W["Persistent runtime"]
    P --> V["ATS / Liquid / Omega verification"]
    W --> V
    A --> V
    V --> E["Evidence and WORM"]
```

| Responsibility | Canonical location |
|---|---|
| Symbolic evaluation and calculus | [kernel/symbolic](kernel/symbolic/), [kernel/calculus](kernel/calculus/) |
| QA5, density, truth maintenance | [kernel/logic](kernel/logic/), [kernel/knowledge](kernel/knowledge/), [kernel/inhibition](kernel/inhibition/) |
| Fitness and world persistence | [kernel/fitness](kernel/fitness/), [kernel/world](kernel/world/) |
| Typed compiler, Go framing, Omega | [compiler/pueir](compiler/pueir/), [compiler/omega](compiler/omega/) |
| Linear, refinement, constitutional checks | [verify/linear](verify/linear/), [verify/refinement](verify/refinement/), [verify/contracts](verify/contracts/), [verify/omega](verify/omega/) |
| Governance equivalence | [verify/governance](verify/governance/) |
| Native world, Vortex and panic | [runtime/poplog](runtime/poplog/), [runtime/vortex](runtime/vortex/), [runtime/panic](runtime/panic/), [runtime/native](runtime/native/) |
| Dex originals and native validation | [array/dex](array/dex/) |
| Quantum and UTQC | [quantum](quantum/) |
| Fixtures and regression | [tests](tests/) |
| Evidence and migration | [evidence](evidence/) |
| Original source and milestone records | [archive](archive/) |

Go closure and Go kernel/Omega remain independent executable implementations under `compiler/pueir/closure/go` and `compiler/pueir/kernel/go`. The original Turing source is preserved in the upstream archive.

## Build and verification

```sh
make build
make test
make verify
make save
make restore
make benchmark
make release-check
```

Each target invokes the existing native implementation with its required runtime. Missing runtimes fail closed. The responsibility-specific includes are in [mk](mk/).

$$
\operatorname{Eval}(W,x)\equiv\operatorname{Eval}(\operatorname{Restore}(\operatorname{Save}(W)),x)
$$

Value, provenance and execution authority remain distinct. ATS handles linear ownership; Liquid Haskell checks semantic refinements; native replay checks operational equivalence; Omega composes acceptance conditions.

## Migration and evidence

- [File migration manifest](evidence/manifests/v1/migration.tsv)
- [Source-lock relocation](evidence/manifests/v1/source-lock-relocation.tsv)
- [Native comparison](evidence/manifests/v1/gate-results.tsv)
- [Frozen v0 inventory](evidence/manifests/v0/repository-inventory.tsv)
- [Original README and research history](archive/milestones/v0/README.md)

V1 organization is not release authority. The independent persistent-authority PR #14 is not part of this migration. No verifier build, replay result, or content hash substitutes for machine-checked semantic obligations.
