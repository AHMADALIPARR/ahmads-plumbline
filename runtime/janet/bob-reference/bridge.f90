! Independent bounded adapter for BOB IDE reference ABI, not the user's
! supplied ABI. MIT upstream attribution and source lock retained.
module pl_bob_reference
 use iso_c_binding
 use, intrinsic :: ieee_arithmetic, only:ieee_is_finite
 use bob_kinds
 use bob_errors
 use bob_rng
 use bob_state
 use bob_gates
 implicit none
contains
 function pl_bob_uniform(p,value) result(status) bind(C)
 type(c_ptr),value::p
 real(c_double),intent(out)::value
 integer(c_int)::status
 type(bob_rng_state),pointer::rng
 value=0;status=BOB_ERROR_INVALID_ARGUMENT
 if(.not.c_associated(p))return
 call c_f_pointer(p,rng)
 if(.not.rng%is_initialized)return
 value=rng%uniform()
 status=bob_get_last_error()
 if(.not.ieee_is_finite(value).or.value<0.or.value>=1)status=BOB_ERROR_INVALID_STATE
 end function
 function pl_bob_state_zero(n) result(p) bind(C)
 integer(c_int),value::n
 type(c_ptr)::p
 character(c_char)::label(1)=['q']
 type(bob_quantum_state),pointer::s
 p=c_null_ptr
 if(n<1.or.n>4)return
 p=bob_state_create(ishft(1_c_int64_t,n),label,1_c_int)
 if(.not.c_associated(p))return
 call c_f_pointer(p,s)
 if(.not.s%is_valid.or..not.allocated(s%amplitudes))then
   call bob_state_destroy(p);p=c_null_ptr;return
 endif
 s%amplitudes=CZERO;s%amplitudes(1)=CONE;s%is_normalized=.true.
 end function
 function pl_bob_state_amp(p,k,re,im) result(status) bind(C)
 type(c_ptr),value::p
 integer(c_int64_t),value::k
 real(c_double),intent(out)::re,im
 integer(c_int)::status
 type(bob_quantum_state),pointer::s
 re=0;im=0;status=BOB_ERROR_INVALID_ARGUMENT
 if(.not.c_associated(p))return
 call c_f_pointer(p,s)
 if(.not.s%is_valid.or..not.allocated(s%amplitudes))return
 if(k<0.or.k>=s%dim)return
 re=real(s%amplitudes(k+1),c_double);im=aimag(s%amplitudes(k+1))
 status=BOB_SUCCESS
 end function
end module
