program bench
  use iso_fortran_env, only: int64
  use user_poly
  implicit none
  integer :: inunit,outunit,trial,k,i
  integer(int64):: a,b,rate
  character(len=256):: source,dest,mode
  character(len=cap):: bits
  character(len=n):: seed,rendered
  logical :: result(0:n-1)
  call get_command_argument(1,source)
  call get_command_argument(2,dest)
  call get_command_argument(3,mode)
  if(mode/='direct'.and.mode/='folded') stop 2
  open(newunit=outunit,file=trim(dest),status='replace',action='write')
  call system_clock(count_rate=rate)
  if(rate<=0)stop 3
  do trial=0,5
    open(newunit=inunit,file=trim(source),status='old',action='read')
    call system_clock(a)
    do k=1,8
      read(inunit,'(A)') bits
      read(inunit,'(A)') seed
      if (len_trim(bits)<1.or.len_trim(seed)/=n.or.verify(trim(bits),'01')/=0.or.verify(seed,'01')/=0) stop 4
      if(mode=='folded')then
        call evaluate_poly(fold_positive(bits),seed,result)
      else
        call evaluate_poly(bits,seed,result)
      end if
      do i=0,n-1
        rendered(i+1:i+1)=merge('1','0',result(i))
      end do
      write(outunit,'(A)') rendered
    end do
    flush(outunit)
    call system_clock(b)
    close(inunit)
    if(trial>0)write(*,'(I0,A,I0)')trial,achar(9),nint(real(b-a,kind=8)*1.0e9_8/real(rate,kind=8),kind=int64)
  end do
  close(outunit)
end program
