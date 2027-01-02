! Bounded compatibility adapter, based on supplied public API and separately
! authorized native BOB IDE modules. No claims of original ABI equivalence.
module bob_repaired_extra
 use iso_c_binding
 use, intrinsic::ieee_arithmetic,only:ieee_is_finite
 use bob_kinds
 use bob_errors
 use bob_rng
 use bob_state
 use bob_gates
 use bob_measurement
 use bob_lattice
 use bob_hamiltonian
 implicit none
contains
 function pl_rng_normal(p,x) result(rc) bind(C)
 type(c_ptr),value::p
 real(c_double),intent(out)::x
 integer(c_int)::rc
 type(bob_rng_state),pointer::r
 real(wp)::a,b
 rc=1;x=0
 if(.not.c_associated(p))return
 call c_f_pointer(p,r)
 a=r%uniform();b=r%uniform()
 if(a<=0.or.a>=1)return
 x=sqrt(-TWO*log(a))*cos(TWO*PI*b)
 rc=0
 end function
 function pl_rng_integer(p,lo,hi,x) result(rc) bind(C)
 type(c_ptr),value::p
 integer(c_int64_t),value::lo,hi
 integer(c_int64_t),intent(out)::x
 integer(c_int)::rc
 type(bob_rng_state),pointer::r
 rc=1;x=0
 if(.not.c_associated(p).or.lo>hi.or.lo< -2147483648_c_int64_t.or.hi>2147483647_c_int64_t)return
 call c_f_pointer(p,r)
 x=r%integer_range(lo,hi);rc=bob_get_last_error()
 end function
 function pl_rng_save(p,bytes) result(rc) bind(C)
 type(c_ptr),value::p
 integer(c_int8_t),intent(out)::bytes(48)
 integer(c_int)::rc
 type(bob_rng_state),pointer::r
 integer(i8)::v(6),x
 integer::i,j
 rc=1;bytes=0
 if(.not.c_associated(p))return
 call c_f_pointer(p,r)
 v=[r%seed,r%state,r%call_count]
 do i=1,6
  do j=0,7
   x=ibits(v(i),8*j,8);if(x>127)x=x-256
   bytes((i-1)*8+j+1)=int(x,c_int8_t)
  enddo
 enddo
 rc=0
 end function
 function pl_rng_restore(bytes) result(p) bind(C)
 integer(c_int8_t),intent(in)::bytes(48)
 type(c_ptr)::p
 type(bob_rng_state),pointer::r
 integer(i8)::v(6),x
 integer::i,j
 v=0;p=c_null_ptr
 do i=1,6
  do j=0,7
   x=iand(int(bytes((i-1)*8+j+1),i8),255_i8)
   v(i)=ior(v(i),ishft(x,8*j))
  enddo
 enddo
 if(all(v(2:5)==0).or.v(6)<0.or.v(6)>1000000000_i8)return
 p=bob_rng_create(v(1));call c_f_pointer(p,r)
 r%state=v(2:5);r%call_count=v(6)
 end function
 function pl_state_init(n,kind,seed) result(p) bind(C)
 integer(c_int),value::n,kind
 integer(c_int64_t),value::seed
 type(c_ptr)::p
 type(bob_quantum_state),pointer::s
 type(bob_rng_state)::rng
 character(c_char)::label(1)=['q']
 integer::i
 p=c_null_ptr
 if(n<1.or.n>4.or.kind<0.or.kind>2)return
 p=bob_state_create(ishft(1_i8,n),label,1_c_int);call c_f_pointer(p,s)
 if(.not.s%is_valid.or..not.allocated(s%amplitudes))then
  call bob_state_destroy(p);p=c_null_ptr;return
 endif
 select case(kind)
 case(0)
  s%amplitudes=CZERO;s%amplitudes(1)=CONE
 case(1)
  s%amplitudes=CONE/sqrt(real(s%dim,wp))
 case(2)
  call rng%init(seed)
  do i=1,int(s%dim)
    s%amplitudes(i)=cmplx(rng%uniform()-0.5_wp,rng%uniform()-0.5_wp,cwp)
  enddo
 end select
 call s%normalize()
 if(bob_get_last_error()/=0)then
  call bob_state_destroy(p);p=c_null_ptr
 endif
 end function
 function pl_state_rotate(p,gate,q,angle) result(rc) bind(C)
 type(c_ptr),value::p
 integer(c_int),value::gate
 integer(c_int64_t),value::q
 real(c_double),value::angle
 integer(c_int)::rc
 type(bob_quantum_state),pointer::s
 rc=1
 if(.not.c_associated(p).or.gate<10.or.gate>12.or..not.ieee_is_finite(angle))return
 call c_f_pointer(p,s)
 if(q<0.or.q>=int(log(real(s%dim,wp))/log(TWO),i8))return
 call apply_rotation_gate(s,gate,q,angle);rc=bob_get_last_error()
 end function
 function pl_state_control(p,gate,c,t) result(rc) bind(C)
 type(c_ptr),value::p
 integer(c_int),value::gate
 integer(c_int64_t),value::c,t
 integer(c_int)::rc
 type(bob_quantum_state),pointer::s
 rc=1
 if(.not.c_associated(p).or.gate<7.or.gate>9)return
 call c_f_pointer(p,s)
 call apply_two_qubit_gate(s,gate,c,t);rc=bob_get_last_error()
 end function
 function pl_state_measure(p,rp,q,bit,prob) result(rc) bind(C)
 type(c_ptr),value::p,rp
 integer(c_int64_t),value::q
 integer(c_int64_t),intent(out)::bit
 real(c_double),intent(out)::prob
 integer(c_int)::rc
 integer(i8)::i,mask
 real(wp)::p0
 type(bob_quantum_state),pointer::s
 type(bob_rng_state),pointer::r
 rc=1;bit=0;prob=0
 if(.not.c_associated(p).or..not.c_associated(rp))return
 call c_f_pointer(p,s);call c_f_pointer(rp,r)
 if(q<0.or.q>=int(log(real(s%dim,wp))/log(TWO),i8))return
 mask=ishft(1_i8,int(q));p0=0
 do i=0,s%dim-1
  if(iand(i,mask)==0)p0=p0+abs(s%amplitudes(i+1))**2
 enddo
 call measure_qubit(s,q,r,bit,collapse=.true._lk)
 rc=bob_get_last_error()
 prob=merge(p0,ONE-p0,bit==0)
 if(prob<0.or.prob>ONE+TOL_NORM)rc=1
 end function
 function pl_state_clone(p) result(q) bind(C)
 type(c_ptr),value::p
 type(c_ptr)::q
 type(bob_quantum_state),pointer::s
 integer(c_int)::n,rc
 q=c_null_ptr
 if(.not.c_associated(p))return
 call c_f_pointer(p,s)
 n=int(log(real(s%dim,wp))/log(TWO))
 q=pl_state_init(n,0_c_int,0_c_int64_t)
 if(.not.c_associated(q))return
 rc=bob_state_copy(p,q)
 if(rc/=0)then
  call bob_state_destroy(q);q=c_null_ptr
 endif
 end function
 function pl_lattice_entropy(p,x) result(rc) bind(C)
 ! Existing BOB observable is normalized connectivity, NOT von Neumann entropy.
 type(c_ptr),value::p
 real(c_double),intent(out)::x
 integer(c_int)::rc
 type(bob_vortex_lattice),pointer::l
 rc=1;x=0
 if(.not.c_associated(p))return
 call c_f_pointer(p,l);x=l%entanglement_entropy();rc=0
 end function
 function pl_lattice_site(p,i,j,k,re,im,en) result(rc) bind(C)
 type(c_ptr),value::p
 integer(c_int64_t),value::i,j,k
 real(c_double),intent(out)::re,im,en
 integer(c_int)::rc
 type(bob_vortex_lattice),pointer::l
 rc=1;re=0;im=0;en=0
 if(.not.c_associated(p))return
 call c_f_pointer(p,l)
 if(.not.l%is_initialized.or.any([i,j,k]<1).or.any([i,j,k]>l%size))return
 re=real(l%vortices(i,j,k)%phase,c_double);im=aimag(l%vortices(i,j,k)%phase)
 en=l%vortices(i,j,k)%energy;rc=0
 end function
 function pl_ham_add_z(p,coefficient,mask) result(rc) bind(C)
 ! Explicit diagonal Pauli-Z product; the supplied bare qubit list has no axis.
 type(c_ptr),value::p
 real(c_double),value::coefficient
 integer(c_int64_t),value::mask
 integer(c_int)::rc
 type(bob_hamiltonian_operator),pointer::h
 complex(cwp),allocatable::term(:,:)
 integer(i8)::i
 rc=1
 if(.not.c_associated(p).or..not.ieee_is_finite(coefficient))return
 call c_f_pointer(p,h)
 if(mask<0.or.mask>=h%dim.or.h%dim>16)return
 allocate(term(h%dim,h%dim));term=CZERO
 do i=0,h%dim-1
  term(i+1,i+1)=cmplx(real(merge(1,-1,mod(popcnt(iand(i,mask)),2)==0),wp),ZERO,cwp)
 enddo
 call h%add_term(term,cmplx(coefficient,ZERO,cwp));rc=bob_get_last_error()
 end function
 function pl_ham_expect(p,sp,x) result(rc) bind(C)
 type(c_ptr),value::p,sp
 real(c_double),intent(out)::x
 integer(c_int)::rc
 type(bob_hamiltonian_operator),pointer::h
 type(bob_quantum_state),pointer::s
 rc=1;x=0
 if(.not.c_associated(p).or..not.c_associated(sp))return
 call c_f_pointer(p,h);call c_f_pointer(sp,s)
 if(h%dim/=s%dim)return
 x=h%expectation_value(s);rc=bob_get_last_error()
 end function
 function pl_ham_diag(p,index,x) result(rc) bind(C)
 type(c_ptr),value::p
 integer(c_int64_t),value::index
 real(c_double),intent(out)::x
 integer(c_int)::rc
 type(bob_hamiltonian_operator),pointer::h
 rc=1;x=0
 if(.not.c_associated(p))return
 call c_f_pointer(p,h)
 if(index<0.or.index>=h%dim)return
 x=real(h%matrix(index+1,index+1),c_double);rc=0
 end function
 function pl_ham_evolve(p,sp,time) result(q) bind(C)
 type(c_ptr),value::p,sp
 real(c_double),value::time
 type(c_ptr)::q
 type(bob_hamiltonian_operator),pointer::h
 type(bob_quantum_state),pointer::s
 integer(i8)::i
 q=c_null_ptr
 if(.not.c_associated(p).or..not.c_associated(sp).or..not.ieee_is_finite(time))return
 call c_f_pointer(p,h);call c_f_pointer(sp,s)
 if(h%dim/=s%dim)return
 q=pl_state_clone(sp)
 if(.not.c_associated(q))return
 call c_f_pointer(q,s)
 do i=1,h%dim
  s%amplitudes(i)=s%amplitudes(i)*exp(-CI*h%matrix(i,i)*time)
 enddo
 end function
 function pl_lattice_create(nx,ny,nz,coupling,seed) result(p) bind(C)
 integer(c_int64_t),value::nx,ny,nz,seed
 real(c_double),value::coupling
 type(c_ptr)::p
 type(bob_vortex_lattice),pointer::l
 integer(i8)::i,j,k,ignored
 p=c_null_ptr
 if(min(nx,ny,nz)<2.or.max(nx,ny,nz)>4.or..not.ieee_is_finite(coupling))return
 p=bob_lattice_create(nx,ny,nz,coupling,seed)
 if(.not.c_associated(p))return
 call c_f_pointer(p,l)
 if(.not.l%is_initialized)then
  call bob_lattice_destroy(p);p=c_null_ptr;return
 endif
 ! Original repeated entanglement updates can amplify the phase magnitude.
 ! Invoke existing normalization/error-correction at initial boundary.
 ignored=l%apply_error_correction()
 do k=1,nz
 do j=1,ny
 do i=1,nx
  if(.not.ieee_is_finite(abs(l%vortices(i,j,k)%phase)).or.abs(abs(l%vortices(i,j,k)%phase)-ONE)>1e-12_wp)then
   call bob_lattice_destroy(p);p=c_null_ptr;return
  endif
 enddo
 enddo
 enddo
 end function
 function pl_lattice_field(p,x0,y0,z0,x1,y1,z1,strength) result(rc) bind(C)
 type(c_ptr),value::p
 integer(c_int64_t),value::x0,y0,z0,x1,y1,z1
 real(c_double),value::strength
 integer(c_int)::rc
 type(bob_vortex_lattice),pointer::l
 integer(i8)::i,j,k
 complex(cwp)::phase
 rc=1
 if(.not.c_associated(p).or..not.ieee_is_finite(strength).or.abs(strength)>1000)return
 call c_f_pointer(p,l)
 if(.not.l%is_initialized)return
 if(any([x0,y0,z0]<1).or.any([x1,y1,z1]>l%size).or.any([x0,y0,z0]>[x1,y1,z1]))return
 ! Explicit instantaneous unit-time phase kick, not a persistent field model.
 phase=exp(-CI*strength)
 do k=z0,z1
 do j=y0,y1
 do i=x0,x1
  l%vortices(i,j,k)%phase=l%vortices(i,j,k)%phase*phase
 enddo
 enddo
 enddo
 rc=0
 end function
end module
