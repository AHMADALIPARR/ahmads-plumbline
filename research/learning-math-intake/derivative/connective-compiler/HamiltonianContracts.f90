program HamiltonianContracts
 use bob_kinds
 use bob_errors
 use bob_state
 use bob_hamiltonian
 implicit none
 type(bob_hamiltonian_operator) :: h
 type(bob_quantum_state) :: s,r
 complex(cwp) :: expected(4,4)
 real(wp),parameter :: tol=1e-12_wp
 h=bob_ising_hamiltonian(2_i8,1.0_wp)
 expected=CZERO
 expected(1,1)=-CONE;expected(2,2)=CONE;expected(3,3)=CONE;expected(4,4)=-CONE
 if(maxval(abs(h%matrix-expected))>tol) stop 1
 call s%allocate(4_i8)
 s%amplitudes=CZERO;s%amplitudes(1)=CI
 call h%apply_to_state(s,r)
 if(maxval(abs(r%amplitudes+ s%amplitudes))>tol) stop 2
 if(abs(h%expectation(s)+1.0_wp)>tol) stop 3
 if(abs(bob_expectation(h%matrix,s)+1.0_wp)>tol) stop 4
 if(abs(bob_variance(h%matrix,s))>tol) stop 5
 call s%allocate(2_i8)
 call h%apply_to_state(s,r)
 if(bob_get_last_error()/=BOB_ERROR_DIMENSION_MISMATCH) stop 6
 print '(A)','hamiltonian_native_checks=6'
end program
