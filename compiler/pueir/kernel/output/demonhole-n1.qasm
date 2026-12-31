// Circuit: demonhole-n1
OPENQASM 3.0;
include "stdgates.inc";
qubit[2] q;
bit[2] c;

cx q[0], q[1];
rz(2) q[1];
cx q[0], q[1];
swap q[0], q[1];
