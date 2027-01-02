program rng_reference
 use bob_kinds
 use bob_rng
 implicit none
 type(bob_rng_state) :: rng
 integer :: i,j
 integer(i8) :: seeds(2)=[42_i8,1234567_i8]
 do j=1,2
   call rng%init(seeds(j))
   do i=1,512
     write(*,'(I0,A,I0,A,I0)') seeds(j),achar(9),i,achar(9),int(rng%uniform()*9007199254740992.0_wp,i8)
   end do
 end do
end program
