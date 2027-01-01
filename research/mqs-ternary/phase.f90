! SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
! MQS-TERNARY-001: exact phase subgroup, not a complete braid model.
module mqs_phase
  use iso_fortran_env, only: int64
  implicit none
contains
  subroutine registers(p,q)
    integer(int64), intent(out) :: p(5,5,0:9),q(4,4,0:9)
    integer(int64) :: s(5,5),c(4,4)
    integer :: i,k
    s=0; c=0; p=0; q=0
    do i=1,4
      s(i+1,i)=1
    end do
    s(1,5)=-1
    do i=1,3
      c(i+1,i)=1
    end do
    c(:,4)=[-1_int64,1_int64,-1_int64,1_int64]
    do i=1,5
      p(i,i,0)=1
    end do
    do i=1,4
      q(i,i,0)=1
    end do
    do k=1,9
      p(:,:,k)=matmul(s,p(:,:,k-1))
      q(:,:,k)=matmul(c,q(:,:,k-1))
    end do
  end subroutine
end module

program check_phase
  use mqs_phase
  use iso_fortran_env, only: real64
  implicit none
  integer(int64) :: p(5,5,0:9),q(4,4,0:9),l(4,5),v(5,5),w(4,4)
  integer(int64) :: x(5),y(4),start,finish,rate
  integer :: a,b,i,j,k,e,word,ops(10),run,mode
  integer, parameter :: reps=1000000
  complex(real64) :: z,u(0:9),basis(5),ref
  real(real64) :: pi
  call registers(p,q)
  pi=acos(-1.0_real64)
  z=cmplx(cos(pi/5),sin(pi/5),real64)
  do i=1,5
    basis(i)=z**(i-1)
  end do
  do i=0,9
    u(i)=z**i
  end do
  l=0
  do i=1,4
    l(i,i)=1
  end do
  l(:,5)=[-1_int64,1_int64,-1_int64,1_int64]
  do a=0,9
    if(any(abs(p(:,:,a))>1).or.any(abs(q(:,:,a))>1)) error stop 'nontrit'
    if(any(matmul(l,p(:,:,a))/=matmul(q(:,:,a),l))) error stop 'projection'
    if(any(transpose(p(:,:,a))/=p(:,:,modulo(-a,10)))) error stop 'transpose'
    do j=1,5
      if(abs(sum(basis*p(:,j,a))-u(a)*basis(j))>1.e-12_real64) error stop 'evaluation'
    end do
    do b=0,9
      if(any(matmul(p(:,:,a),p(:,:,b))/=p(:,:,modulo(a+b,10)))) error stop '5D product'
      if(any(matmul(q(:,:,a),q(:,:,b))/=q(:,:,modulo(a+b,10)))) error stop '4D product'
    end do
  end do
  do word=0,1023
    v=p(:,:,0); w=q(:,:,0); e=0; ref=(1.0_real64,0.0_real64)
    do i=1,10
      a=merge(4,7,btest(word,i-1)); ops(i)=a
      e=modulo(e+a,10)
      v=matmul(p(:,:,a),v); w=matmul(q(:,:,a),w); ref=u(a)*ref
    end do
    if(any(v/=p(:,:,e)).or.any(w/=q(:,:,e))) error stop 'word'
    if(abs(sum(basis*v(:,1))-ref)>1.e-12_real64) error stop 'word evaluation'
    do i=10,1,-1
      a=modulo(-ops(i),10)
      v=matmul(p(:,:,a),v); w=matmul(q(:,:,a),w)
    end do
    if(any(v/=p(:,:,0)).or.any(w/=q(:,:,0))) error stop 'inverse word'
  end do
  print '(a)', 'PASS phase=10 pairs_per_register=100 words=1024 inverse_words=1024'
  if(command_argument_count()>0) stop
  print '(a)', 'mode,batch,repetitions,elapsed_ns,final_exponent'
  call system_clock(count_rate=rate)
  e=0
  do i=1,reps
    e=modulo(e+merge(4,7,mod(i,7)<3),10)
  end do
  do run=1,5
    do k=0,2
      mode=modulo(k+run-1,3)
      x=p(:,1,0); y=q(:,1,0); ref=(1.0_real64,0.0_real64)
      call system_clock(start)
      select case(mode)
      case(0)
        do i=1,reps
          a=merge(4,7,mod(i,7)<3); x=matmul(p(:,:,a),x)
        end do
      case(1)
        do i=1,reps
          a=merge(4,7,mod(i,7)<3); y=matmul(q(:,:,a),y)
        end do
      case(2)
        do i=1,reps
          a=merge(4,7,mod(i,7)<3); ref=u(a)*ref
        end do
      end select
      call system_clock(finish)
      select case(mode)
      case(0)
        if(any(x/=p(:,1,e))) error stop 'bench 5D'
      case(1)
        if(any(y/=q(:,1,e))) error stop 'bench 4D'
      case(2)
        if(abs(ref-u(e))>1.e-8_real64) error stop 'bench complex'
      end select
      print '(i0,4(a,i0))', mode,',',run,',',reps,',',nint(real(finish-start,real64)*1.e9_real64/real(rate,real64),int64),',',e
    end do
  end do
end program
