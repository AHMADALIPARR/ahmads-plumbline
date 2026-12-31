// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
use utqc_core::{Circuit,DoubleGate,Gate,Pass,Qubit,SingleGate};
use utqc_linear::{LinearCheck,ResourceTracker};
use utqc_worm::{WormChain,WormSeal};

fn single(gate:SingleGate,target:usize)->Gate{Gate::Single{gate,target:Qubit(target)}}
fn cnot(control:usize,target:usize)->Gate{Gate::Double{gate:DoubleGate::CNOT,control:Qubit(control),target:Qubit(target)}}
fn one(n:usize,gates:Vec<Gate>)->Circuit {
    let mut c=Circuit::new(n,0);
    for g in gates { c.add_gate(g).unwrap(); }
    c
}

fn main() {
    use SingleGate::{Hadamard as H,PauliX as X};
    println!("linear_single={:?}",ResourceTracker::check_circuit(&one(1,vec![single(H,0)])));
    let seq=one(1,vec![single(H,0),single(X,0)]);
    println!("linear_sequential={:?}",ResourceTracker::check_circuit(&seq));
    println!("pass_sequential={:?}",LinearCheck.run(seq));
    let empty=one(1,vec![]);
    println!("linear_unused={:?}",ResourceTracker::check_circuit(&empty).unwrap().verify_no_leaks());
    println!("control_only={:?}",ResourceTracker::check_circuit(&one(2,vec![cnot(0,1)])));
    let mut bad=one(1,vec![]);
    println!("bad_target_add_gate={:?}",bad.add_gate(single(H,2)));
    bad.gates.push(single(H,2));
    println!("bad_target_tracker={:?}",ResourceTracker::check_circuit(&bad));
    println!("pass_bad_target={:?}",LinearCheck.run(bad));
    let mut bc=one(1,vec![]);
    println!("bad_control_add_gate={:?}",bc.add_gate(cnot(2,0)));
    println!("aliased_control_target_depth={}",one(1,vec![cnot(0,0)]).depth());
    println!("depth_parallel={}",one(2,vec![single(H,0),single(H,1)]).depth());
    println!("depth_synchronized={}",one(2,vec![single(H,0),single(X,0),single(H,0),cnot(0,1),single(H,1),single(X,1)]).depth());
    let s=WormSeal::seal("ORDINARY","sample-payload",10);
    println!("genuine_seal={}",s.verify());
    let mut changed=s.clone();
    changed.steps += 1;
    println!("changed_steps_verifies={}", changed.verify());
    let mut ch=WormChain::new();
    ch.append("ORDINARY","sample-payload",10);
    ch.append("FOLLOWUP","sample-payload",11);
    println!("genuine_chain={:?}",ch.verify());
}
