program foldcheck
  use user_poly
  implicit none
  character(len=cap):: bits
  character(len=n):: seed,rendered
  character(len=170):: reduced
  logical:: r(0:n-1)
  integer:: ios,i
  do
    read(*,'(A)',iostat=ios)bits
    if(ios<0)exit
    if(ios/=0)stop 1
    read(*,'(A)',iostat=ios)seed
    if(ios/=0)stop 1
    reduced=fold_positive(bits)
    call evaluate_poly(reduced,seed,r)
    do i=0,n-1
      rendered(i+1:i+1)=merge('1','0',r(i))
    end do
    write(*,'(A,A,A)')reduced,achar(9),rendered
  end do
end program
