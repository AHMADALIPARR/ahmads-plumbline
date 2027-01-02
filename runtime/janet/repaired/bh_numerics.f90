! Native numerical derivative of the supplied entropy formula, not a recovered external library.
module bh_numerics
 use iso_c_binding
 implicit none
contains
 function bh_entropy(m,a) result(s) bind(C)
 real(c_double),value::m,a
 real(c_double)::s
 real(c_double)::rp
 rp=m+sqrt((m-a)*(m+a))
 s=2*acos(-1.0_c_double)*m*rp
 end function
end module
