program arithmetic_driver
 use iso_fortran_env, only:int64
 use sae_arithmetic
 implicit none
 character::op
 integer::ios,status
 integer(int64)::g,e,m,h,r
 do
   read(*,*,iostat=ios) op,g,e,m,h
   if(ios<0)exit
   if(ios/=0)error stop 1
   select case(op)
   case('E')
    call modexp(g,e,m,h,r,status)
   case('I')
    call modinv(g,m,r,status)
   case default
    error stop 2
   end select
   write(*,'(I0,1X,I0)')status,r
 enddo
end program
