# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Strict canonical lowercase full-byte hex, one line; no evaluator.
BEGIN { digits="0123456789abcdef" }
NR==1 {
  if (length($0)==0 || length($0)%2 || $0~/[^0-9a-f]/) exit 1
  for (i=1;i<=length($0);i+=2)
    printf "%c",16*(index(digits,substr($0,i,1))-1)+index(digits,substr($0,i+1,1))-1
}
NR>1 { exit 1 }
END { if (NR!=1) exit 1 }
