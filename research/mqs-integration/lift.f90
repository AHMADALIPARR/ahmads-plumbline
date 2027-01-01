! SPDX-License-Identifier: MPL-2.0
! Integral regular representation of the fixed two-channel model.
program mqs_lift
  use mqs_phase, only: registers
  use iso_fortran_env, only: int64
  implicit none
  integer(int64) :: p(5,5,0:9),q(4,4,0:9),a(4,4),f(8,8),r(8,8),ri(8,8)
  integer(int64) :: g(8,8,0:3),id(8,8),m(8,8),b(8,8),conj(4,4),kmat(8,8),metric(8,8)
  integer :: n,code,i,j,t,d,ops(6),count,maxcoeff
  call registers(p,q)
  a=q(:,:,1)+q(:,:,9)-q(:,:,0)
  id=0; f=0; r=0; ri=0; kmat=0; metric=0
  do i=1,8
    id(i,i)=1
  end do
  f(1:4,1:4)=a; f(1:4,5:8)=a; f(5:8,1:4)=q(:,:,0); f(5:8,5:8)=-a
  r(1:4,1:4)=q(:,:,4); r(5:8,5:8)=q(:,:,7)
  ri(1:4,1:4)=q(:,:,6); ri(5:8,5:8)=q(:,:,3)
  g(:,:,0)=r; g(:,:,1)=matmul(f,matmul(r,f)); g(:,:,2)=ri; g(:,:,3)=matmul(f,matmul(ri,f))
  if(any(matmul(f,f)/=id)) error stop 'F involution'
  if(any(matmul(g(:,:,0),matmul(g(:,:,1),g(:,:,0)))/=matmul(g(:,:,1),matmul(g(:,:,0),g(:,:,1))))) &
    error stop 'braid relation'
  if(all(g(:,:,0)==g(:,:,1))) error stop 'generator collision'
  ! Ring conjugation is not ordinary transpose of a 4D block.
  do i=1,4
    conj(:,i)=q(:,1,modulo(1-i,10))
  end do
  metric(1:4,1:4)=q(:,:,0); metric(5:8,5:8)=a
  count=0; maxcoeff=0
  do n=0,6
    do code=0,4**n-1
      t=code; m=id
      do i=n,1,-1
        ops(i)=modulo(t,4); t=t/4
      end do
      do i=1,n
        m=matmul(g(:,:,ops(i)),m)
      end do
      b=m
      do i=n,1,-1
        b=matmul(g(:,:,modulo(ops(i)+2,4)),b)
      end do
      if(any(b/=id)) error stop 'word inverse'
      ! Reconstruct the ring adjoint by conjugating each coefficient vector,
      ! then using the regular representation of its four coefficients.
      kmat(1:4,1:4)=mult(matmul(conj,m(1:4,1)))
      kmat(1:4,5:8)=mult(matmul(conj,m(5:8,1)))
      kmat(5:8,1:4)=mult(matmul(conj,m(1:4,5)))
      kmat(5:8,5:8)=mult(matmul(conj,m(5:8,5)))
      if(any(matmul(kmat,matmul(metric,m))/=metric)) error stop 'metric'
      maxcoeff=max(maxcoeff,int(maxval(abs(m))))
      ! Canonical 16 ring coefficients in row-major block order.
      write(*,'(i0,1x,i0,16(1x,i0))') n,code,m(1:4,1),m(1:4,5),m(5:8,1),m(5:8,5)
      count=count+1
    end do
  end do
  write(*,'(a,1x,i0,1x,i0)') 'PASS',count,maxcoeff
contains
  function mult(x) result(y)
    integer(int64), intent(in) :: x(4)
    integer(int64) :: y(4,4)
    integer :: k
    y=0
    do k=1,4
      y=y+x(k)*q(:,:,k-1)
    end do
  end function
end program
