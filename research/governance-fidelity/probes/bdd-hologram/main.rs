// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
use utqc_core::{Circuit,Gate,Qubit,SingleGate,DoubleGate,Pass};
use utqc_bdd::{BddNode,BddVerifier,BddCheck};
use sovereign_hologram_runtime::{HologramConfig,HologramRuntime};
fn check(key:&str, value: impl std::fmt::Debug) { println!("{key}\t{value:?}"); }
fn main() {
 let x=Gate::Single {gate:SingleGate::PauliX,target:Qubit(0)};
 let h=Gate::Single {gate:SingleGate::Hadamard,target:Qubit(1)};
 let cnot=Gate::Double {gate:DoubleGate::CNOT,control:Qubit(0),target:Qubit(1)};
 let swap=Gate::Double {gate:DoubleGate::SWAP,control:Qubit(0),target:Qubit(1)};
 let z=Gate::Single {gate:SingleGate::PauliZ,target:Qubit(1)};
 let assignments=[[false,false],[false,true],[true,false],[true,true]];
 let mut a=Circuit::new(2,2); a.add_gate(cnot.clone()).unwrap();
 let mut b=Circuit::new(3,2); b.add_gate(cnot.clone()).unwrap();
 let mut c=Circuit::new(2,2); c.add_gate(swap.clone()).unwrap();
 check("R01_EQ_GATE_SAME",BddVerifier::verify_equivalent(&a,&a.clone()));
 check("R02_EQ_GATE_DIFF",BddVerifier::verify_equivalent(&a,&c));
 check("R03_EQ_GATE_WIDTH",BddVerifier::verify_equivalent(&a,&b));
 check("R04_BDDPASS_ERROR",BddCheck.run((a.clone(),b)));
 let mut dd=Circuit::new(2,2); dd.add_gate(x.clone()).unwrap(); dd.add_gate(x.clone()).unwrap();
 check("R05_DOUBLE_NOT_VS_EMPTY",BddVerifier::verify_equivalent(&dd,&Circuit::new(2,2)));
 c=a.clone(); c.add_measurement(Qubit(0),1).unwrap();
 check("R06_DIFFERENT_MEASUREMENTS",BddVerifier::verify_equivalent(&a,&c));
 let u=BddNode::variable(1,BddNode::terminal(false),BddNode::terminal(true));
 check("R07_MISSING",BddVerifier::evaluate(&u,&[]));
 for (key,g) in [("R08_X",x),("R09_CNOT",cnot.clone()),("R10_H",h),("R11_SWAP",swap),("R12_Z",z)] {
   let n=BddVerifier::gate_to_bdd(&g,2);
   check(key,assignments.iter().map(|a| BddVerifier::evaluate(&n,a)).collect::<Vec<_>>());
 }
 check("R13_NUMVARS_IGNORED",BddVerifier::gate_to_bdd(&cnot,0)==BddVerifier::gate_to_bdd(&cnot,2));
 let d=HologramConfig::default(); check("R14_DEFAULT",(d.worm_seal,d.agent_governance,d.max_steps));
 let v=HologramRuntime::new(HologramConfig{worm_seal:false,agent_governance:false,max_steps:u64::MAX});
 let cfg=v.config(); check("R15_CUSTOM",(cfg.worm_seal,cfg.agent_governance,cfg.max_steps));
}
