Require Import Reals Lra Field.
Open Scope R_scope.
Record MetricTensor := {
  g_tt : R;
  g_rr : R;
  g_thth : R;
  g_phph : R;
  g_tph : R
}.
Definition example_metric : MetricTensor := {| g_tt := -0.59999999999999998; g_rr := 1.66666666666666674; g_thth := 25.00000000000000000; g_phph := 17.70183545683928017; g_tph := 0.00000000000000000 |}.
Definition block_det (m:MetricTensor) := g_tt m * g_phph m - g_tph m * g_tph m.
Theorem lorentzian_block_determinant : forall m, block_det m < 0 -> g_rr m > 0 -> g_thth m > 0 -> block_det m * g_rr m * g_thth m < 0.
Proof. intros m Hd Hr Ht. replace 0 with (0 * g_thth m) by ring. apply Rmult_lt_compat_r; [exact Ht|]. replace 0 with (0 * g_rr m) by ring. apply Rmult_lt_compat_r; assumption. Qed.
Definition entropy (M:R) := 4 * PI * M * M.
Theorem schwarzschild_entropy_formula : forall M:R, M > 0 -> entropy M = 4 * PI * M * M.
Proof. intros; reflexivity. Qed.
Theorem first_law_schwarzschild : forall M dM:R, M>0 -> dM = (1/(4*M)/(2*PI))*(8*PI*M*dM).
Proof. intros M dM H. field. split; [lra|pose proof PI_RGT_0; lra]. Qed.
