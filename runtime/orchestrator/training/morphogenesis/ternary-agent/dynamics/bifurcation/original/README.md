# Ternary bifurcation agent — bounded computational prototype

This is a new derivative experiment inspired by the supplied FIRRTL TernaryNucleus contract and the supercritical pitchfork normal form, not a port of a recovered DBM generator or a biological model. No repository changes. No physical observations, learned weights, authority or World Tick commitments.

## Mathematical contract

Continuous reference: dx/dt = mu*x - x^3 + h; potential V=x^4/4-mu*x^2/2-h*x. The unbiased continuous pitchfork occurs at mu=0. Restricting x to {-1,0,+1} yields a finite minimization problem, **not** an equivalent continuous dynamical system. With scale Q=16, m=Q*mu, b=Q*h, 4Q*V=(Q-2*m)*x^2-4*b*x on trits. The unbiased finite minimizer changes at mu=1/2. At the threshold all three tie. Above it the two polarities tie if h=0. The minimizer bit mask records ambiguity; a unique minimizer proposes a state update, while a tie holds the prior state and reports abstention. A neutral trit and an abstention are not interchangeable. No stochastic branch choice or unverified evidence.

Encoding 0=-1, 1=0, 2=+1; code 3 illegal. C99 checks signed carry -2 rejection, 27 valid addition triples out of 64 binary encodings, STI involution, 243 valid packed bytes / 13 invalid, and 1024 five-code patterns. Fortran checks valid carry arithmetic and packing round trips independently. The C99 and Fortran finite minimization/transition outputs match byte-for-byte for 49*33 parameter combinations and all three previous states, 4851 rows total. Tested domains m=-16..32 and b=-16..16. No claims outside those domains.

Run `./check.sh` with a C99 compiler and gfortran. The script builds fresh in a temporary directory, compares canonical records, and prints their count, digest and decision counts. No Python dependency. GHC and firtool were unavailable; no Haskell or FIRRTL compilation claimed. The supplied FIRRTL is not included or changed. Correct the original generator so `TritAdd.ok` also rejects `cin=-2`; assertions alone are not a hardware write gate. Only accepted proposals may later be passed to the existing PUEIR/QA5 admission boundary.
