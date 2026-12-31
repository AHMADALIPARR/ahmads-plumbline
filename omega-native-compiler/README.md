# Historical Omega compiler snapshot

The first merged snapshot was superseded by the alignment closure in
commit `9c6e221`. The current implementation is
[`omega-acceptance/`](../omega-acceptance/) and
[`omega-alignment-closure/work/`](../omega-alignment-closure/work/).
The old duplicate Haskell sources remain available in Git history at
`f842d49`; the dated evidence files in this directory are historical
records, not current verification results.

`verify.sh` and `verify-s8.sh` delegate to the active verification
scripts. Native replay without Liquid: `make check-omega-native` at
the repository root.
