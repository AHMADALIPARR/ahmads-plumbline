# quipper-utils 0.9.0.0 — vendored, patched for GHC >= 8.10

Upstream quipper 0.9.0.0 (2019) was written for GHC <= 8.8. Its
`Quipper/Utils/Template/Lifting.hs` does not compile under
GHC 8.10.7 (the GHC this project builds with — liquid-fixpoint
0.8.10.7 is tested on 8.10.7 and panics GHC 8.8.4, and
liquidhaskell 0.8.6.2 requires GHC < 8.7, so 8.10.7 is the only
GHC that satisfies both halves of the dependency closure).

GHC 8.10 changed `TH.TupE` from `[Exp]` to `[Maybe Exp]`
(tuple sections). Two sites in `Lifting.hs` were updated;
nothing else in this directory differs from the Hackage
tarball `quipper-utils-0.9.0.0.tar.gz`:

- `expTHtoAST (TH.TupE exps)`: the incoming list is now
  `[Maybe TH.Exp]`; a `Nothing` (tuple section) has no
  representation in quipper's AST, so it is reported with
  the file's own `errorMsg` convention instead of being
  silently dropped.
- `expASTtoTH (TupE exps)`: AST tuples are always complete,
  so the outgoing list is wrapped with `map Just`.

This directory is a local package listed in `cabal.project`
(`packages: ., vendor/quipper-utils`); it shadows the Hackage
`quipper-utils` 0.9.0.0. If upstream ever releases a version
that builds on GHC 8.10, delete this directory and the
`cabal.project` entry.
