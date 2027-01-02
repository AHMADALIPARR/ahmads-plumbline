program probe
 use iso_fortran_env, only:int64
 use sovereign_modexp_kernel
 implicit none
 character(len=8) :: arg
 call get_command_argument(1,arg)
 if (arg=='wide')then
   print *,modexp_dynamic_odd(5_int64,127_int64,100_int64,128_int64)
 else
   print *,modexp_dynamic_odd(5_int64,13_int64,100_int64,4_int64)
 endif
end program
