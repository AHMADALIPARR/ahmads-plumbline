! Bounded deterministic derivative of Sovereign Algorithm Engine RetryDaemon.
! Original source and license preserved in archive/upstream/sovereign-algorithm-engine.
module sae_retry
 use iso_fortran_env, only:real64
 use, intrinsic :: ieee_arithmetic, only:ieee_is_finite
 implicit none
 private
 integer,parameter,public::n_skills=1000,max_retries=32
 real(real64),parameter::phi=1.618033988749895_real64
 type,public::RetryDaemon
   real(real64)::amplitude_vector(n_skills)=0.0_real64
   real(real64)::moduli_state=1.0_real64
   integer::retry_count=0
 end type
 public::new_retry_daemon,think_again
contains
 subroutine new_retry_daemon(a,d,status)
 real(real64),intent(in)::a(n_skills)
 type(RetryDaemon),intent(out)::d
 integer,intent(out)::status
 real(real64)::norm
 d=RetryDaemon()
 status=1
 if(.not.all(ieee_is_finite(a)))return
 if(any(a<0.0_real64).or.any(a>1.0_real64))return
 norm=sqrt(sum(a*a))
 if(norm<=tiny(norm))return
 d%amplitude_vector=a/norm
 status=0
 end subroutine
 subroutine think_again(d,penalty,roll,skill,status)
 type(RetryDaemon),intent(inout)::d
 real(real64),intent(in)::penalty,roll
 integer,intent(out)::skill,status
 real(real64)::a(n_skills),mu,norm,cumulative
 integer::i
 status=1;skill=0
 if(.not.ieee_is_finite(penalty).or..not.ieee_is_finite(roll))return
 if(penalty<0.0_real64.or.penalty>1.0_real64.or.roll<0.0_real64.or.roll>=1.0_real64)return
 if(d%retry_count<0.or.d%retry_count>=max_retries)return
 if(.not.ieee_is_finite(d%moduli_state))return
 if(d%moduli_state<1.0_real64.or.d%moduli_state>phi**max_retries)return
 if(.not.all(ieee_is_finite(d%amplitude_vector)))return
 if(any(d%amplitude_vector<0.0_real64).or.any(d%amplitude_vector>1.0_real64))return
 if(abs(sum(d%amplitude_vector**2)-1.0_real64)>1e-12_real64)return
 mu=d%moduli_state*phi
 do i=1,n_skills
   a(i)=max(d%amplitude_vector(i)*(1.0_real64-penalty)+abs(sin(mu*real(i,real64))),0.01_real64)
 enddo
 norm=sqrt(sum(a*a));if(.not.ieee_is_finite(norm).or.norm<=0.0_real64)return
 a=a/norm
 cumulative=0.0_real64
 skill=n_skills
 do i=1,n_skills
   cumulative=cumulative+a(i)**2
   if(roll<cumulative)then
     skill=i;exit
   endif
 enddo
 d%amplitude_vector=a;d%moduli_state=mu;d%retry_count=d%retry_count+1;status=0
 end subroutine
end module
