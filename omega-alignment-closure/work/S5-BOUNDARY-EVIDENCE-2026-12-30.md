# S5 sovereign-boundary-lattice — Evidence (2026-12-30)

Stage S5 (PrimeMask -> Boundary) of Ω-NONREC, base-only Haskell.
No push, no merge, no repo edit. Work is in the isolated workspace only.
Status DEADLOCK (verified tool, not acceptance; no independent verifier
of the full kernel has run).

## Deliverables

- `OmegaBoundary.hs` — module OmegaBoundary (stage + port)
- `OmegaBoundaryDriver.hs` — module Main (driver, exits 0 iff all pass)
- Build artifacts: `build-s5/` (driver `build-s5/omega-boundary-driver`)

## 11 per-stage fields (each from an actual run)

- SOURCE_PROVENANCE=sovereign-boundary-lattice/src/lib.rs (150 lines) +
  sovereign-prime-mask/src/lib.rs (S4 input encoding), pinned head
  1071e10357339c28f8443c98d6c456a7d1715812, read as plain text only.
  Rust fixtures NOT RUN (no cargo/rustc on the host).
- TYPED_INPUT=Artifact 'PrimeMask, canonical payload
  `primemask:<decimal u64>` (strict; see Encodings below).
- TYPED_OUTPUT=Artifact 'Boundary, canonical payload
  `boundary:v1|seed=<p>,<b>|anchor=<a>|orbit=<m>|total=12288|orbits=[2048,2048,2048,2048,2048,2048]|free=true`.
- NATIVE_EXECUTION=GHC 8.10.7, `--make -Wall -O2 -hide-all-packages
  -package base`, 0 warnings, exit 0. Driver exit 0, ALL PASS.
- DIFFERENTIAL_TESTS=Rust #[test] vectors replayed from source (NOT
  executed in Rust): test_lattice_tiling 9/9 (total 12288, free, 6x
  orbit 2048); test_roundtrip 12288/12288 indices. Plus orbit
  partition 12288/12288 (each index in exactly one orbit) and
  involution 12288/12288 (apply twice == identity, mask 1365).
  Driver total: 67 grouped checks PASS, 0 failed (36,928 individual
  assertions); full log /tmp/s5-driver.log.
- LIQUID_REFINEMENTS=LIQUID: SAFE, 5213 constraints checked, exit 0,
  Liquid 0.8.10.7. Annotations: ValidP/ValidB/ValidIndex/ValidMask
  types, indexParts bound, generatorAt bound, isValidIndex/isValidP/
  isValidMask iff-specs, latticeSize/anchorCount equalities, 3
  negative controls (reject index 12288, p 48, mask 2048). Two
  benign "WARNING: Found false" diagnostics at parseSeedField Left
  branches (lines 692, 695); verdict is still SAFE. No refinement
  was weakened to get SAFE (three genuinely-failing specs were
  fixed by restructuring code instead: exact-value refinements on
  constants, raw arithmetic at indexParts call sites, a literal
  generator-pair list in urefApply, total anchorAt lookup).
  No refinement for the continuous geometry (outstanding).
- DETERMINISM_CHECKS=4/4 PASS: stage run twice on masks 0 and
  123456789; payload and seal bit-for-bit identical both times.
- SHA256_SEAL=OmegaSeal.sealStage, stage id 5, genesis prev seal,
  evidence `boundaryLattice:certificate-verified`, policy 1, world
  digest c3e78ce0...7834. Verified by recomputation (verifySeal).
  Sample (primemask:123456789):
  `bfdf8ec721e8eec63175362fea44ecc33a79bd6b10e9b323a097f9af525fe9a6`
  (full 64 hex; tampered artifact and corrupted hash both rejected).
- NEGATIVE_CONTROLS=12/12 rejected by real failure paths: N1
  malformed primemask payload; N2 overflowing u64; N3 empty payload;
  N4 latticeFromIndex 12288; N5 mkLatticeElement p=48; N6
  mkLatticeElement b=256; N7 urefApply mask 2048; N8 urefApply on
  invalid element (p=48); N9 tampered boundary payload (orbit);
  N10 tampered boundary payload (total); N11 bad version field;
  N12 orbitDistinctSize anchor 0 == 2048 (control).
- DIRECT_RECURSION=0 (audit script over all 45 top-level definitions
  in OmegaBoundary.hs: no function calls itself).
- TRANSITIVE_RECURSION=none (no top-level function in the module is
  recursive, so no transitive recursive call exists; iteration is via
  library combinators map/foldl'/traverse/sort/group only).
- BENCHMARK_RESULTS=NOT_RUN (no benchmark performed).

## Rust audit (sovereign-boundary-lattice/src/lib.rs, 150 lines)

Public items: LatticeError::IndexOutOfBounds(usize) (defined, never
constructed); LatticeElement {p: u8, b: u8}, SIZE=12288, new,
to_index (p*256+b), from_index (no validation); URef
{generators: [u64; 11]}, canonical() = powers of 2, apply(element,
mask: u16) XORs generators for set bits then from_index(index %
SIZE); ANCHORS (6, p in {0,8,16,24,32,40}, b=0); OrbitCertificate;
LatticeCertificate {total_elements, orbit_sizes: [usize; 6],
is_free_action}, verify() (all 2048 masks per anchor, HashSet).
#[test]s: test_lattice_tiling (total 12288, free, 6x 2048);
test_roundtrip (12288 indices). No floating point anywhere (exact
integer arithmetic only). No reference to b(r), Phi(r), throat, or
embedding anywhere in the crate.

Defects found and corrected (documented in the module header):
- D-BL-1: IndexOutOfBounds never constructed; new/from_index
  unvalidated (from_index(12288) yields p=48). Corrected: Either
  smart constructors.
- D-BL-2: apply() silently wraps with `% SIZE`. Corrected: validate
  and Left on violation, no wrap (XOR with mask<2048 preserves bits
  >=11, so the wrap is unnecessary for valid input).
- D-BL-3: verify() orbit_sizes are loop-iteration counts (always
  2048), not distinct counts. Corrected: distinct counts (sort+group).
- D-BL-4 (prime-mask crate): product() uses wrapping_mul on u128;
  the 64-prime primorial exceeds 2^128. Not ported as wrapping;
  exact Integer product provided instead.
- D-BL-5: apply() takes u16 mask, silently ignores bits 11..15.
  Corrected: masks > 2047 rejected.
Governance analogues (§2 of the SOVEREIGN-UTQC evidence): C1
(seal verified by exact recomputation, never length-only); C9
(errors preserved as typed Either, never swallowed).

## Implemented vs OUTSTANDING

IMPLEMENTED (discrete, verified by the driver): lattice G = P x B
(|G| = 12288), flat-index bijection, URef 11-involution XOR action
(canonical generators 2^0..2^10), 6 anchors, orbit computation,
lattice certificate (total 12288, 6x 2048 distinct, free action),
prime-mask decode (strict u64 decimal), seed reduction
(mask mod 12288), anchor/orbit identification, canonical
boundary encoding with strict re-verifying decode, OmegaSeal seal.
OUTSTANDING (0 verified, NOT claimed): the continuous geometry —
b(r), Phi(r), throat conditions, embedding equations. The Rust
crate does not implement or reference them, and neither does this
port. Nothing here establishes any geometric claim.

## Encodings

INPUT (S5-side contract; no S4 brief file exists in the workspace —
searched — and OmegaCompiler.primeMask is Left StageUnimplemented,
so no S4-produced payload exists to conform to; defined here from
sovereign-prime-mask/src/lib.rs PrimeMask(u64)):
`primemask:<decimal>`, canonical unsigned 64-bit decimal
(0..18446744073709551615), no sign/spaces/leading zeros, nothing
else. Bit k set iff the k-th prime of P_64 is attached. Seed index
= mask mod 12288.

OUTPUT (canonical, round-trip verified):
`boundary:v1|seed=<p>,<b>|anchor=<a>|orbit=<m>|total=<t>|orbits=[<s0>,...,<s5>]|free=true|false`
where <a> is the anchor index (0..5) whose orbit contains the seed
and <m> the unique mask (0..2047) with apply(anchor, m) == seed.
decodeBoundaryPayload re-verifies by recomputing the full
certificate and the anchor/orbit relation.

Samples (verified by an actual run, /tmp/s5-sample):
- primemask:123456789 ->
  `boundary:v1|seed=45,21|anchor=5|orbit=1301|total=12288|orbits=[2048,2048,2048,2048,2048,2048]|free=true`
- primemask:0 -> `boundary:v1|seed=0,0|anchor=0|orbit=0|total=12288|...|free=true`
- primemask:18446744073709551615 ->
  `boundary:v1|seed=15,255|anchor=1|orbit=2047|total=12288|...|free=true`

## Integration note

boundaryStage :: Artifact 'PrimeMask -> Either StageError
(Artifact 'Boundary) builds the Boundary artifact with
OmegaCompiler.unsafeTestArtifact because MkArtifact is private to
OmegaCompiler (the sanctioned test-only escape hatch for isolated
stage verification). The integration that rewires
OmegaCompiler.boundaryLattice will construct via MkArtifact
directly; payload encoding and validation are unchanged by that
rewiring. OmegaCompiler.hs itself was NOT modified (read-only).
