# RETRY-DAEMON-001 — bounded numerical strategy sampler

The original Fortran RetryDaemon.think_again is preserved under
archive/upstream/sovereign-algorithm-engine/original. The bounded derivative
retains the global penalty, golden-ratio moduli shift, sinusoidal modulation,
positive amplitude floor and normalized cumulative sampling. The caller
provides the roll (no hidden compiler-specific random_number state).
Explicit finite-domain checks, positive norm, index bounds, and maximum 32
transitions. A rejected transition leaves state unchanged. Initialization
requires finite nonnegative amplitudes <=1 and nonzero norm, then normalizes.

32 deterministic seeds, 16 updates each, independently evaluated with C99
and the same 32-bit LCG roll stream. All 1,000 amplitude components per update
are compared to the C99 reference with scaled 1e-12 tolerance, plus selected
index and normalized squared mass. Both optimized and checked Fortran builds.
This is a numerical classical stochastic policy, not quantum sampling or a
cross-platform bit-exact claim. Eight invalid controls, no uncontrolled loops.

The original update applies the same penalty to every skill and adds
state-dependent modulation; it does not selectively reinforce the successful
skill. No evidence yet that it learns efficient strategy rankings. The next
separate retry-learning experiment should compare uniform, fixed, bounded
adaptive and restored adaptive policies using the same qualified objective
stream, with selected-skill reward, explicit cost and abstention. Integer
weights and pinned RNG would be a distinct derivative rather than a silent
change to the original amplitude semantics. #81 stays frozen.
