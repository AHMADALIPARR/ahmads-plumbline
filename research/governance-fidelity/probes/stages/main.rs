// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
use sovereign_field_simd::SimdGoldilocks as F;
use sovereign_poly::Polynomial as P;
use sovereign_resonance_word::{ResonanceWord,R96};
use sovereign_prime_mask::PrimeMask;
use sovereign_boundary_lattice::{LatticeElement as L,URef,LatticeCertificate};
use sovereign_pirtm::{PirtnProgram,TensorOp,PirtnLower};
use utqc_core::{Circuit,Gate,Qubit,Pass};
use utqc_quantum::{Qft,Qpe,Grover,Shor,compile_to_goldilocks};
use utqc_paper::export_circuit_theorem;
use std::panic::catch_unwind;
fn main() {
    println!("S1.D1.from_canonical(p)\t{}", F::from_canonical(F::P).0);
    println!("S1.D1.neg(p+1)_panics\t{}", catch_unwind(|| F::from_canonical(F::P+1).neg()).is_err());
    println!("S1.D2.batch_mismatch_panics\t{}", catch_unwind(|| F::batch_mul(&[F::ONE], &[])).is_err());
    println!("S2.DP1.degree([1,0])\t{}",P::new(vec![F::ONE,F::ZERO]).degree());
    println!("S2.DP1.degree(zero)\t{}",P::zero().degree());
    println!("S2.DP2.cancel\t{:?}",P::new(vec![F::ONE,F::ONE]).add(&P::new(vec![F::ONE.neg(),F::ONE.neg()])).coeffs);
    println!("S2.DP3.mul([],[])_panics\t{}",catch_unwind(||P::new(vec![]).mul(&P::new(vec![]))).is_err());
    println!("S2.DP3.mul([],[1,1])\t{:?}",P::new(vec![]).mul(&P::new(vec![F::ONE,F::ONE])).coeffs);
    println!("S3.D1.fromLattice(48,0)\t{}",R96::from_lattice(48,0).0);
    println!("S3.D2.wordToField(p)\t{}",ResonanceWord(F::P).to_field().0);
    println!("S3.D2.wordFromField(127)\t{}",ResonanceWord::from_field(F::new(127)).0);
    println!("S3.D2.wordToField(127)\t{}",ResonanceWord(127).to_field().0);
    println!("S3.D2.wordClass(127)\t{}",ResonanceWord(127).class());
    println!("S3.D3.pack(96,0)_panics\t{}",catch_unwind(||ResonanceWord::pack(96,0)).is_err());
    println!("S4.CPM1.set64\t{}",PrimeMask::EMPTY.set(64).0);
    println!("S4.CPM1.clear64\t{}",PrimeMask::FULL.clear(64).0);
    println!("S4.CPM2.prime64\t{}",PrimeMask::prime_value(64));
    println!("S4.CPM3.full_product\t{}",PrimeMask::FULL.product());
    println!("S5.DBL1.from_index12288\t{:?}",L::from_index(12288));
    println!("S5.DBL1.mk(48,0)\t{:?}",L::new(48,0));
    println!("S5.DBL2.apply_invalid\t{:?}",URef::canonical().apply(L::new(48,0),0));
    println!("S5.DBL3.certificate\t{:?}",LatticeCertificate::verify());
    println!("S5.DBL5.apply_mask2048\t{:?}",URef::canonical().apply(L::new(0,0),2048));
    let test_ops = [
      ("D1.perm_transposition",TensorOp::Permute{input:0,out:1,axes:vec![1,0,2]}),
      ("D1.perm_cycle",TensorOp::Permute{input:0,out:1,axes:vec![2,0,1]}),
      ("D2.perm_other_input_out",TensorOp::Permute{input:2,out:0,axes:vec![2,0,1]}),
      ("D3.scalar_zero",TensorOp::ScalarMul{tensor:0,out:1,scalar:0}),
      ("D3.scalar_collision",TensorOp::ScalarMul{tensor:0,out:2,scalar:3}),
      ("D4.contract",TensorOp::Contract{a:0,b:1,out:2,axis:1}),
      ("D6.bad_index",TensorOp::MatMul{a:9,b:1,c:2}),
      ("D7.clamp_axis",TensorOp::Contract{a:0,b:1,out:2,axis:100}),
      ("D9.reshape_program",TensorOp::Reshape{input:0,shape:vec![1]}),
      ("D10.mul",TensorOp::MatMul{a:0,b:1,c:2}),
      ("D10.add",TensorOp::Add{a:0,b:1,out:2}),
    ];
    for (key, op) in test_ops {
        let mut p=PirtnProgram::new(3); p.add_op(op);
        let result=p.lower_to_circuit();
        match result {
            Ok(c)=>println!("S6.{key}\t{:?}; validate={:?}",c.gates,c.validate()),
            Err(e)=>println!("S6.{key}\t{:?}; pass={:?}",e,PirtnLower.run(p)),
        }
    }
    println!("S8.DQFT1.qft2\t{:?}",Qft::circuit(2,0).unwrap().gates);
    let qpe=Qpe::circuit(2,2).unwrap();
    println!("S8.DQPE1.qpe2\t{:?}; measurements={}",qpe.gates,qpe.measurements.len());
    println!("S8.DGROVER1.grover2\t{:?}",Grover::circuit(2,1).unwrap().gates);
    println!("S8.DSHOR1.shor4_equals_qpe2\t{}",Shor::circuit(4).unwrap()==qpe);
    println!("S8.DCORE1.qft3_depth\t{}",Qft::circuit(3,0).unwrap().depth());
    let mut c=Circuit::new(1,0);
    for angle in [0.0011,0.0019,1e30] { c.add_gate(Gate::Rotation{target:Qubit(0),angle}).unwrap(); }
    println!("S8.DCORE2.rotations\t{:?}",compile_to_goldilocks(&c));
    println!("S12.D3.export_unverified\t{:?}",export_circuit_theorem(&Circuit::new(2,2)));
}
