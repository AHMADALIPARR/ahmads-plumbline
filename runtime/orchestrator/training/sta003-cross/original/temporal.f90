! Independent Rule 90 polynomial evaluator, periodic width 1021.
! Input: one line MSB-first binary exponent, then one line seed coefficients x^0..x^1020.
program temporal
  use iso_fortran_env, only: error_unit
  implicit none
  integer, parameter :: n=1021, cap=4096
  character(len=cap) :: bits
  character(len=n) :: seed
  logical :: p(0:n-1), q(0:n-1), v(0:n-1), out(0:n-1)
  integer :: ios, k, i, j, l
  read(*,'(A)',iostat=ios) bits
  if (ios/=0) stop 1
  read(*,'(A)',iostat=ios) seed
  if (ios/=0) stop 1
  l=len_trim(bits)
  if (l<1 .or. len_trim(seed)/=n) stop 2
  if (verify(bits(:l),'01')/=0 .or. verify(seed,'01')/=0) stop 2
  p=.false.; p(0)=.true.
  do k=1,l
    ! Square the polynomial in GF(2)[X]/(X^n-1).
    q=.false.
    do i=0,n-1
      j=modulo(2*i,n)
      q(j)=q(j).neqv.p(i)
    end do
    p=q
    ! Multiply by X+X^-1 for a set exponent bit.
    if(bits(k:k)=='1') then
      do i=0,n-1
        q(i)=p(modulo(i-1,n)).neqv.p(modulo(i+1,n))
      end do
      p=q
    end if
  end do
  do i=0,n-1
    v(i)=seed(i+1:i+1)=='1'
  end do
  ! Apply the resulting polynomial via cyclic convolution.
  out=.false.
  do j=0,n-1
    if (.not.p(j)) cycle
    do i=0,n-1
      out(i)=out(i).neqv.v(modulo(i-j,n))
    end do
  end do
  do i=0,n-1
    write(*,'(I1)',advance='no') merge(1,0,out(i))
  end do
  write(*,*)
end program
