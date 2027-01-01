  end subroutine
  ! Independent Horner reduction with cyclic carry; no copied Dex limb routine.
  function fold_positive(bits) result(out)
    character(len=*), intent(in) :: bits
    character(len=170) :: out
    logical :: r(0:169), carry, old
    integer :: k,i
    r=.false.
    do k=1,len_trim(bits)
      r=cshift(r,-1)
      carry=bits(k:k)=='1'
      i=0
      do while(carry .and. i<170)
        old=r(i)
        r(i)=.not.old
        carry=old
        i=i+1
      end do
      if(carry) r(0)=.true.
    end do
    do i=0,169
      out(170-i:170-i)=merge('1','0',r(i))
    end do
  end function
end module
