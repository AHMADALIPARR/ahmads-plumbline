program driver
 use iso_fortran_env, only:int64,real64
 use, intrinsic::ieee_arithmetic, only:ieee_value,ieee_quiet_nan
 use sae_retry
 implicit none
 type(RetryDaemon)::d,before
 real(real64)::a(n_skills),penalty,roll,nan
 integer(int64)::rng
 integer::seed,i,k,idx,status,controls
 do seed=1,32
  do i=1,n_skills
   a(i)=real(mod(i*seed,97)+1,real64)/97.0_real64
  enddo
  call new_retry_daemon(a,d,status);if(status/=0)error stop 1
  rng=int(seed,int64)
  do k=1,16
   rng=modulo(1664525_int64*rng+1013904223_int64,4294967296_int64)
   roll=real(rng,real64)/4294967296.0_real64
   penalty=real(mod(seed+k,5),real64)/4.0_real64
   call think_again(d,penalty,roll,idx,status)
   if(status/=0.or.idx<1.or.idx>n_skills.or.d%retry_count/=k)error stop 2
   if(abs(sum(d%amplitude_vector**2)-1.0_real64)>1e-12_real64)error stop 3
   write(*,'(3(I0,1X),ES25.16E3,1000(1X,ES25.16E3))')seed,k,idx,d%moduli_state,d%amplitude_vector
  enddo
 enddo
 controls=0
 a=0.0_real64
 call new_retry_daemon(a,d,status);if(status==0)error stop 4
 controls=controls+1
 a=1.0_real64;call new_retry_daemon(a,d,status);if(status/=0)error stop 5
 before=d;nan=ieee_value(0.0_real64,ieee_quiet_nan)
 call think_again(d,-0.1_real64,0.5_real64,idx,status);call unchanged()
 call think_again(d,1.1_real64,0.5_real64,idx,status);call unchanged()
 call think_again(d,0.5_real64,1.0_real64,idx,status);call unchanged()
 call think_again(d,0.5_real64,-0.1_real64,idx,status);call unchanged()
 call think_again(d,nan,0.5_real64,idx,status);call unchanged()
 call think_again(d,0.5_real64,nan,idx,status);call unchanged()
 d%retry_count=max_retries;before=d
 call think_again(d,0.5_real64,0.5_real64,idx,status);call unchanged()
 if(controls/=8)error stop 6
 write(0,'(A,I0)') "invalid_controls=",controls
contains
 subroutine unchanged()
 if(status==0.or.idx/=0.or.d%retry_count/=before%retry_count)error stop 7
 if(any(abs(d%amplitude_vector-before%amplitude_vector)>0.0_real64))error stop 8
 if(abs(d%moduli_state-before%moduli_state)>0.0_real64)error stop 9
 controls=controls+1
 end subroutine
end program
