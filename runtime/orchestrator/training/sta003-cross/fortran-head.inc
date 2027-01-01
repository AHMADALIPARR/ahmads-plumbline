module user_poly
  implicit none
  integer, parameter :: n=1021, cap=4096
contains
  subroutine evaluate_poly(bits,seed,out)
    character(len=*), intent(in) :: bits,seed
    logical, intent(out) :: out(0:n-1)
    logical :: p(0:n-1), q(0:n-1), v(0:n-1)
    integer :: k,i,j,l
    l=len_trim(bits)
