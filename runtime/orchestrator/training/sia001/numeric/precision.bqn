# SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SnapKitty-Opaque-1.0
# Separate diagnostic: for 0 <= a,b < q=2^31-1, radix 2^16.
# Each product is <2^47; no rounded integer above the exact binary64 range.
q ← 2147483647
SafeMul ← {
  hi ← q | 𝕨 × ⌊ 𝕩 ÷ 65536
  lo ← q | 𝕨 × 65536 | 𝕩
  q | (q | hi × 65536) + lo
}
