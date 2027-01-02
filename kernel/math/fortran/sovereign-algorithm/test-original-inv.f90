program probe
 use iso_fortran_env, only:int64
 use sovereign_modinv_kernel
 implicit none
 integer(int64)::r
 r=modinv(3_int64,10_int64)
 print '(I0)',r
end program
