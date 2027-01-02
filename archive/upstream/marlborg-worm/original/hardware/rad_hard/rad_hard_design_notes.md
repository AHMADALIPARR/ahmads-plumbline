# Radiation-Hardened Layout for Space-Grade Deployment

## Architecture: TMR + Pseudo-ELT + Recursive Voting

### SEU (Single Event Upset) Protection
- **Triple Modular Redundancy**: All logic triplicated with 10λ physical separation
- **Recursive Voting**: L1 triplicated voters → final majority voter
- **Detection**: SEU flag raised on any replica disagreement

### TID (Total Ionizing Dose) Protection
- **Pseudo-ELT**: Continuous fin with electrostatic dummy gate isolation
- **Mechanism**: Dummy gates tied to off-state (VSS for NMOS, VDD for PMOS)
  permanently hold intermediate fin in deep accumulation, overpowering trapped oxide charge
- **Advantage over planar ELT**: Compatible with FinFET quantized grid rules

### Performance Penalties (vs. standard cells)
| Parameter         | Standard | TID-Hardened | Delta  |
|-------------------|----------|--------------|--------|
| Area              | 1.0x     | 1.33x        | +33%   |
| Input Capacitance | 1.0x     | 1.15x        | +15%   |
| Propagation Delay | 1.0x     | 1.08x        | +8%    |
| Leakage Power     | 1.0x     | 0.85x        | -15%   |

### DRC Waiver Required
```tcl
# Waive STI spacing rules between abutted TID-hardened cells
set_drc_waiver -rule "RX.S.1" -cells [get_cells -hierarchical * -filter "ref_name =~ *_TID"]
```

### Radiation Tolerance Targets
- TID: > 300 krad(Si) (LEO mission lifetime)
- SEU: < 1e-10 errors/bit/day (GEO environment)
- SEL: Immune (FinFET inherent latch-up resistance + guard rings)
