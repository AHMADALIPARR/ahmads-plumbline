# Archival upstream Quipper demos

These two source files are unchanged from the former root library; they are
not compiled. Other unexposed upstream Quipper drafts remain in their existing
source locations. The original `vendor/quipper-utils` tree is retained in
Git history at `5fdc225`; it is no longer shipped or required.

The root library now exports `PUEIR.Circuits`, using the repository's checked
circuit constructors. Its Bell and transfer circuits implement the explicitly
named control/target ordering. In upstream
[Quipper 0.9.0.0](https://hackage.haskell.org/package/quipper-language-0.9.0.0),
`controlled_not` takes target first (see `Quipper/Internal/Generic.hs`).
The old demo calls supplied control first, so those calls are not equivalent
to the new native circuits. Native measurement is an instruction, not a
random sampler; no work, erasure, or battery excitation law is implied.
