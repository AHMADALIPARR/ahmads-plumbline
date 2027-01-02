! SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
program life_reference
 implicit none
 integer,parameter::maxside=24,maxcells=maxside*maxside
 integer::s,a,b,key,i,x(9),stat,id,prev,mode,n,steps,t,r,c,y,z,count,k
 integer::grid(maxside,maxside),next(maxside,maxside)
 character(len=32)::arg
 character(len=maxcells)::buf
 call get_command_argument(1,arg)
 select case(trim(arg))
 case('truth')
  do s=-1,1
   do a=-1,1
    do b=-1,1
     y=0
     if(s==-1)y=a
     if(s==1)y=b
     if(s==0.and.a==b)y=a
     write(*,'(i0,3(1x,i0))')s,a,b,y
    end do
   end do
  end do
 case('local')
  do key=0,511
   do i=1,9
    x(i)=-1
    if(btest(key,i-1))x(i)=1
   end do
   call local(key,x)
  end do
 case('one')
  read(*,*,iostat=stat)x
  if(stat/=0)stop 1
  call local(0,x)
 case('trajectory')
  prev=0
  do
   read(*,*,iostat=stat)id,mode,n,steps,buf
   if(stat<0)exit
   if(stat/=0)stop 2
   if(id/=prev+1.or.mode<0.or.mode>1.or.n<3.or.n>maxside.or.steps<0.or.steps>64.or.len_trim(buf)/=n*n)stop 3
   prev=id
   do r=1,n
    do c=1,n
     k=(r-1)*n+c
     if(buf(k:k)/='-'.and.buf(k:k)/='+')stop 4
     grid(r,c)=merge(1,0,buf(k:k)=='+')
    end do
   end do
   do t=0,steps
    do r=1,n
     do c=1,n
      k=(r-1)*n+c;buf(k:k)=merge('+','-',grid(r,c)==1)
     end do
    end do
    write(*,'(i0,3(1x,i0),1x,a)')id,mode,n,t,buf(:n*n)
    if(t==steps)exit
    do r=1,n
     do c=1,n
      count=0
      do y=-1,1
       do z=-1,1
        if(y/=0.or.z/=0)count=count+at(r+y,c+z)
       end do
      end do
      next(r,c)=merge(1,0,count==3.or.(count==2.and.grid(r,c)==1))
     end do
    end do
    grid(:n,:n)=next(:n,:n)
   end do
  end do
  if(prev==0)stop 5
 case default
  stop 6
 end select
contains
 integer function at(rr,cc)
 integer,intent(in)::rr,cc
 integer::wr,wc
 at=0
 if(mode==1)then
  wr=modulo(rr-1,n)+1;wc=modulo(cc-1,n)+1;at=grid(wr,wc)
 else if(rr>=1.and.rr<=n.and.cc>=1.and.cc<=n)then
  at=grid(rr,cc)
 end if
 end function
 subroutine local(key,xx)
 integer,intent(in)::key,xx(9)
 integer::nl,center,u,raw,bias,energies(-1:1),q,mask,result,truth
 if(any(abs(xx)/=1))stop 7
 center=(xx(1)+1)/2;nl=sum((xx(2:9)+1)/2);u=2*nl-6+center
 raw=2-u*u
 if(raw==0)stop 8
 bias=merge(1,-1,raw>0)
 mask=0;result=0
 do q=-1,1
  energies(q)=-4*bias*q
 end do
 do q=-1,1
  if(energies(q)==minval(energies))then
   mask=ibset(mask,q+1);result=q
  end if
 end do
 truth=merge(1,-1,nl==3.or.(nl==2.and.center==1))
 if(popcnt(mask)/=1.or.result/=truth)stop 9
 write(*,'(i0,6(1x,i0))')key,xx(1),nl,raw,bias,mask,result
 end subroutine
end program
