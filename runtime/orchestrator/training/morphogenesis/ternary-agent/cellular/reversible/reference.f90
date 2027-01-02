! SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
program reference
 implicit none
 integer::r,k,a,b,c,f,p,i,ps(3),cs(3),ns(3),back(3),v
 integer,parameter::custom(0:6)=[0,1,2,1,0,2,1]
 character(32)::arg
 character,parameter::tab=achar(9)
 call get_command_argument(1,arg)
 select case(trim(arg))
 case('outputs')
  do r=0,255
   write(*,'(a,a,i0,a)',advance='no')'B',tab,r,tab
   do k=0,7
    write(*,'(i0)',advance='no')merge(1,0,btest(r,k))
   end do
   write(*,*)
  end do
  do r=0,2186
   write(*,'(a,a,i0,a)',advance='no')'T',tab,r,tab
   do k=0,63
    a=k/16;b=mod(k/4,4);c=mod(k,4)
    if(max(a,b,c)>=3)then
     write(*,'(a)',advance='no')'x'
    else
     write(*,'(i0)',advance='no')mod(r/3**(a+b+c),3)
    end if
   end do
   write(*,*)
  end do
 case('paired')
  do f=0,3
   do p=0,26
    do k=0,26
     do i=1,3
      ps(i)=mod(p/3**(3-i),3);cs(i)=mod(k/3**(3-i),3)
     end do
     do i=1,3
      a=cs(modulo(i-2,3)+1);b=cs(i);c=cs(mod(i,3)+1)
      select case(f)
      case(0);v=mod(a+c,3)
      case(1);v=mod(a+b+c,3)
      case(2);v=mod(2*a+b+c,3)
      case(3);v=custom(a+b+c)
      end select
      ns(i)=modulo(v-ps(i),3);back(i)=modulo(v-ns(i),3)
     end do
     if(any(back/=ps))stop 1
     write(*,'(i0,a,i0,a,i0,a,3i1,a,3i1)')f,tab,p,tab,k,tab,ns,tab,back
    end do
   end do
  end do
 case default
  stop 2
 end select
end program
