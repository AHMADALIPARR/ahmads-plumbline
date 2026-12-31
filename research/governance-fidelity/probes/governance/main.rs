// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
use utqc_agent::{AgentGovernance, AgentIdentity, AgentRole, GovernanceRecord, GovernanceVote};
use sovereign_covenant::SovereigntyCovenant;

fn identity(role: AgentRole, permissions: &[&str]) -> AgentIdentity {
    AgentIdentity { name: "fixture".into(), role, permissions: permissions.iter().map(|s| s.to_string()).collect() }
}

fn vote(approved: bool) -> GovernanceVote {
    GovernanceVote { agent: "fixture".into(), approved, reason: "synthetic fixture".into() }
}

fn main() {
    let mut governance = AgentGovernance::new();
    governance.register(identity(AgentRole::Governor, &[]));
    let auto = governance.collect_votes("fixture");
    println!("C2_AUTO\t{}", auto.votes.len() == 1 && auto.is_approved());
    governance.register(identity(AgentRole::Compiler, &["custom_fixture_permission"]));
    println!("C3_DUPLICATE\t{}", governance.collect_votes("fixture").votes.len() == 2
        && governance.find("fixture").unwrap().role == AgentRole::Governor);
    let mut record = GovernanceRecord::new("fixture");
    record.add_vote(vote(true));
    record.add_vote(vote(true));
    println!("C4_DUPLICATE_APPEND\t{}", record.votes.len() == 2);
    record.add_vote(vote(false));
    println!("C5_MAJORITY\t{}", record.is_approved());
    let mut single = AgentGovernance::new();
    single.register(identity(AgentRole::Compiler, &["custom_fixture_permission"]));
    println!("C6_FREE_FORM\t{}", single.check_permission("fixture", "custom_fixture_permission").is_ok());
    println!("C12_DEFAULT\t{}", SovereigntyCovenant::default().verify());
    let disabled = SovereigntyCovenant { transparency: false, ..Default::default() };
    println!("C12_FALSE_FLAG\t{}", !disabled.verify());
}
