-- SPDX-License-Identifier: MPL-2.0
-- Separate revised address algebra; original SparseVoxelEncoding.lean unchanged.
import Std
namespace MQSVoxel

def pack (radix high low : Nat) : Nat := radix * high + low

theorem unpack_div (radix high low : Nat) (pos : 0 < radix) (bounded : low < radix) :
    pack radix high low / radix = high := by
  unfold pack
  rw [Nat.mul_add_div pos, Nat.div_eq_of_lt bounded, Nat.add_zero]

theorem unpack_mod (radix high low : Nat) (bounded : low < radix) :
    pack radix high low % radix = low := by
  unfold pack
  rw [Nat.add_comm, Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt bounded]

def encode (v t i j k u : Nat) : Nat := pack t (pack v (pack v i j) k) u

def decode (v t c : Nat) : Nat × Nat × Nat × Nat :=
  (c / t / v / v, c / t / v % v, c / t % v, c % t)

theorem address_roundtrip (v t i j k u : Nat)
    (hv : 0 < v) (ht : 0 < t) (hj : j < v) (hk : k < v) (hu : u < t) :
    decode v t (encode v t i j k u) = (i,j,k,u) := by
  unfold encode decode
  rw [unpack_div t _ _ ht hu, unpack_mod t _ _ hu,
      unpack_div v _ _ hv hk, unpack_mod v _ _ hk,
      unpack_div v _ _ hv hj, unpack_mod v _ _ hj]

theorem address_injective (v t i j k u i' j' k' u' : Nat)
    (hv : 0 < v) (ht : 0 < t)
    (hj : j < v) (hk : k < v) (hu : u < t)
    (hj' : j' < v) (hk' : k' < v) (hu' : u' < t)
    (h : encode v t i j k u = encode v t i' j' k' u') :
    (i,j,k,u) = (i',j',k',u') := by
  have h' := congrArg (decode v t) h
  rw [address_roundtrip v t i j k u hv ht hj hk hu,
      address_roundtrip v t i' j' k' u' hv ht hj' hk' hu'] at h'
  exact h'

-- The historical unconditional signed-noise claim is false; this exact
-- integer version has a separate explicit nonnegative assumption.
theorem nonnegative_noise (base eps delta : Int) (he : 0 ≤ eps) (hd : 0 ≤ delta) :
    base ≤ base + eps + delta := by omega

theorem negative_noise_counterexample (base : Int) : ¬ base ≤ base + (-1) + 0 := by
  omega

#print axioms unpack_div
#print axioms unpack_mod
#print axioms address_roundtrip
#print axioms address_injective
#print axioms nonnegative_noise
#print axioms negative_noise_counterexample
end MQSVoxel
