! SPDX-License-Identifier: AGPL-3.0-only
program levy_ref
  use iso_fortran_env, only: real64
  implicit none
  integer :: n, k, i, j, h, u, pp, sp
  real(real64), allocatable :: dw(:,:), l(:,:), w(:), qv(:), s(:), s2(:), m2(:), m4(:), pre(:)
  real(real64) :: c, x, x2, t
  character(len=512) :: root, prefix, arg, file
  character(len=8), parameter :: tags(5)=[character(len=8)::'brownian','drift','variance','matched','mismatch']
  call get_command_argument(1, root)
  call get_command_argument(2, prefix)
  call get_command_argument(3,arg); read(arg,*) n
  call get_command_argument(4,arg); read(arg,*) k
  if (n < 2 .or. k < 1) error stop 1
  t=real(k,real64)/64.0_real64
  allocate(dw(k,n),l(k,n),w(n),qv(n),s(n),s2(n),m2(n),m4(n),pre(k))
  open(newunit=pp,file=trim(root)//'/'//trim(prefix)//'-paths-fortran.tsv',status='replace')
  open(newunit=sp,file=trim(root)//'/'//trim(prefix)//'-summary-fortran.tsv',status='replace')
  do h=1,5
    file=trim(root)//'/'//trim(prefix)//'/'//trim(tags(h))//'_dW.csv'
    open(newunit=u,file=trim(file),status='old')
    do i=1,n
      read(u,*)dw(:,i)
    end do
    close(u)
    file=trim(root)//'/'//trim(prefix)//'/'//trim(tags(h))//'_L.csv'
    open(newunit=u,file=trim(file),status='old')
    do i=1,n
      read(u,*)l(:,i)
    end do
    close(u)
    do i=1,n
      c=0; qv(i)=0; s(i)=0; s2(i)=0; m2(i)=0; m4(i)=0
      do j=1,k
        x=dw(j,i)
        pre(j)=c
        s2(i)=s2(i)+c*x
        c=c+x
        qv(i)=qv(i)+x*x
        s(i)=s(i)+l(j,i)*x
        x2=(8.0_real64*x)**2
        m2(i)=m2(i)+x2
        m4(i)=m4(i)+x2*x2
      end do
      w(i)=c
      m2(i)=m2(i)/real(k,real64)
      m4(i)=m4(i)/real(k,real64)
      if (abs(w(i)**2-qv(i)-2*s2(i))>1e-12_real64) error stop 2
      write(pp,'(a,a,i0)',advance='no')trim(tags(h)),achar(9),i
      write(pp,'(*(a,es25.16e3))')achar(9),w(i),achar(9),qv(i),achar(9),s(i),achar(9),s2(i), &
        achar(9),m2(i),achar(9),m4(i),(achar(9),pre(j),j=1,k)
    end do
    write(sp,'(a,*(a,es25.16e3))')trim(tags(h)),achar(9),sum(qv)/n,achar(9),z(w,0.0_real64), &
      achar(9),z(w*w,t),achar(9),z(s,0.0_real64),achar(9),z(s2,0.0_real64), &
      achar(9),(sum(m4)/n)/(sum(m2)/n)**2
  end do
  close(pp); close(sp)
contains
  function z(x,mu) result(res)
    real(real64), intent(in) :: x(:), mu
    real(real64) :: res, avg, ss
    avg=sum(x)/size(x)
    ss=sum((x-avg)**2)
    if(ss<=0) error stop 3
    res=(avg-mu)/sqrt(ss/(real(size(x),real64)*real(size(x)-1,real64)))
  end function
end program
