package MarlborgICPGuard;

// Explicit interface for the authorization boundary
interface ICPGuard_IFC;
    (* always_ready, always_enabled *)
    method Action put_telemetry(Bit#(16) s_bh_fixed, Bit#(16) h_measured_fixed, Bool priority_ok);

    (* always_ready *)
    method Bool access_granted();

    (* always_ready *)
    method Bool overflow_flag();
endinterface

(* synthesize *)
module mkICPGuard(ICPGuard_IFC);
    // State registers
    Reg#(Bit#(16)) s_bh <- mkReg(0);
    Reg#(Bit#(16)) h_measured <- mkReg(0);
    Reg#(Bool) priority_valid <- mkReg(False);

    // Output latches
    Reg#(Bool) out_access <- mkReg(False);
    Reg#(Bool) out_overflow <- mkReg(False);

    // Atomic evaluation rule: fires implicitly when state changes
    rule evaluate_authorization;
        Bool entropy_ok = (h_measured <= s_bh);

        // Overflow only triggers if priority was valid but entropy failed
        out_overflow <= (!entropy_ok) && priority_valid;

        // Access strictly requires both
        out_access <= priority_valid && entropy_ok;
    endrule

    method Action put_telemetry(Bit#(16) s_bh_in, Bit#(16) h_measured_in, Bool prio_in);
        s_bh <= s_bh_in;
        h_measured <= h_measured_in;
        priority_valid <= prio_in;
    endmethod

    method Bool access_granted() = out_access;
    method Bool overflow_flag() = out_overflow;
endmodule

endpackage
