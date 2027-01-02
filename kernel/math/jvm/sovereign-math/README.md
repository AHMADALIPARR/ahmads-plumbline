# JVM-MATH-001 — Sovereign Euclidean division

Upstream: [SNAPKITTYWEST/sovereign-math at 33f9f29](https://github.com/SNAPKITTYWEST/sovereign-math/tree/33f9f294764508398aacc27dba07af029fd6afb1).
The original Java sources and complete upstream license notice are retained byte-for-byte in upstream/. The derivative uses the upstream AGPL-3.0-or-later option and preserves provenance. Upstream copyright: Ahmad Ali Parr / SNAPKITTYWEST, Bel Esprit D'Accord Irrevocable Trust.

| Preserved file | Git blob |
|---|---|
| upstream/LiquidJava/DivisionLock.java | 1f76ce43fcab773af2c023a2c7c5f8e05eff9917 |
| upstream/LiquidJava/DivisionModuloLock.java | 4fc1486de031f735b64470ee6830dc4c1340c164 |
| upstream/LICENSE | c018583bc210095fd1ac2cbddde5bf59752b0c80 |

The original code remains reference-only: Java int quotient overflows at MIN/-1 and int abs(MIN) overflows. EuclideanDivision.java uses BigInteger for both quotient and remainder, rejects zero divisors, and supplies exact signed half-open bin indices. It preserves the integer identity n=q*d+r and 0<=r<abs(d) without fixed-width overflow. This is not a constant-time cryptographic primitive. The upstream Lean source (blob f6352d61662ebb0d7dd86a09ad3d1b3c8d122802) contains a sorry and is not imported or credited. LiquidJava refinement verification is not claimed.

## Native replay

From this directory, with JDK 17 or later and a fresh temporary directory:

```sh
out=$(mktemp -d)
javac --release 17 -Xlint:all -Werror -d "$out" EuclideanDivision.java EuclideanDivisionTest.java &&
java -cp "$out" EuclideanDivisionTest
rm -rf "$out"
```

Tested twice with OpenJDK 21.0.12.1 targeting Java 17, using the exact derivative Git blobs verified after publication. Both runs returned:

```text
small=65280 edge=110 random=4096 bins=3217 rejects=3
```

The division oracle uses BigInteger.mod with a positive modulus and exact division of n-r; binning is checked against floorDiv on small values and a 64-bit overflow boundary. 72,706 cases per run. This is bounded executable qualification, not a universal mechanized proof or an independent arithmetic library comparison.

| Derivative | SHA-256 |
|---|---|
| EuclideanDivision.java | 2e61ee54a2c2137b47bb3ccd17511ecadfa0d6717de77d5b756ab4cb6ae0cce6 |
| EuclideanDivisionTest.java | 824f16cb4d8e4249b13682a3bf2699b0dc2b2e06877840b3d217a8d495ca08a6 |

## CERN boundary

The bin helper accepts exact integer-unit inputs only. A photon mass reconstructed using transcendental functions is not made exact by quantization. If an independently computed interval straddles a bin boundary, mark the assignment unresolved rather than round it into a bin. Negative and overflow indices are retained for the caller to classify. No ROOT input, physical uncertainty claim, Go/PUEIR admission, actual CERN histogram fitting, holdout access, or World Tick commitment is part of this gate. CERN branches remain unchanged.

Next integration: photon curation consumes qualified exact-unit values or bounded intervals via the existing Go record boundary and compares JVM bin assignments with the native reference. No build-system or third-party JVM dependency added.
