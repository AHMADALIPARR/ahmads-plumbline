# ========================================================================
# SOVEREIGN LEVIATHAN NODE LICENSE
# License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
# ========================================================================
#
# This file is a covered work under the GNU Affero General Public License,
# version 3, together with the Sovereign Leviathan additional terms.
#
# Hark, though this node be but a spark,
# Its covenant endureth through the dark.
#
# Ignorantia juris non excusat.
# ========================================================================
#
# NOTE (recovery PR): the license header above was previously written
# with ';' comment markers, which are not valid Nix comments and
# would break nix parsing. The license TEXT is unchanged; only the
# comment markers were repaired to '#'.
#
# NOTE: there is no flake.lock in this repository, so the inputs
# below (nixpkgs nixos-unstable, flake-utils) are UNPINNED. Nix
# verification was NOT performed in the recovery PR (no nix runtime
# on the host); do not treat this flake as verified until `nix flake
# check` runs successfully.

{
  description = "SGML + Parlog interpreter with raw C GC";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        hpkgs = pkgs.haskellPackages;
        pkg = hpkgs.callCabal2nix "parlog-sgml" ./. { };
      in {
        packages.default = pkg;

        devShells.default = hpkgs.shellFor {
          packages = _: [ pkg ];
          nativeBuildInputs = with pkgs; [
            cabal-install
            haskell-language-server
            gcc
            gdb
            ats2
            opensp # optional: onsgmls for strict SGML DTD validation
            sbcl # QA5 Common Lisp engine (src/Franz/qa5-core.lisp)
            racket # QA5 Racket reactive engine (src/Franz/qa5-reactive.rkt)
          ];
        };
      });
}
