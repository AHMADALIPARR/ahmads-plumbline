! SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
program reverse_reference
 implicit none
 integer,parameter::maxp=256
 integer::m,s,a,b,f,g,x,direct,chain,id,rule,n,stat,last,p(maxp),i,k,env(3)
 character(len=32)::arg
 character(len=8192)::line
 call get_command_argument(1,arg)
 select case(trim(arg))
 case('preimage')
  do m=0,7
   do s=-1,1
    do a=-1,1
     do b=-1,1
      write(*,'(i0,4(1x,i0))')m,s,a,b,merge(1,0,btest(m,sel(s,a,b)+1))
     end do
    end do
   end do
  end do
 case('composition')
  do f=0,26
   do g=0,26
    do m=0,7
     direct=0;chain=pre(f,pre(g,m))
     do x=-1,1
      if(btest(m,app(g,app(f,x))+1))direct=ibset(direct,x+1)
     end do
     if(direct/=chain)stop 1
     write(*,'(i0,4(1x,i0))')f,g,m,direct,chain
    end do
   end do
  end do
 case('eval')
  last=0
  do
   read(*,'(a)',iostat=stat)line
   if(stat<0)exit
   if(stat/=0)stop 2
   read(line,*,iostat=stat)id,rule,n
   if(stat/=0.or.id/=last+1.or.(rule/=30.and.rule/=90).or.n<1.or.n>maxp)stop 3
   last=id;read(line,*,iostat=stat)id,rule,n,p(:n)
   if(stat/=0)stop 4
   write(*,'(i0,1x,i0,1x)',advance='no')id,rule
   do k=0,7
    if(k>0)write(*,'(a)',advance='no')','
    write(*,'(i0)',advance='no')merge(1,-1,btest(rule,k))
   end do
   write(*,'(a)',advance='no')' '
   do k=0,7
    do i=1,3
     env(i)=merge(1,-1,btest(k,3-i))
    end do
    if(k>0)write(*,'(a)',advance='no')','
    write(*,'(i0)',advance='no')execute(p(:n),env)
   end do
   write(*,*)
  end do
  if(last==0)stop 5
 case default
  stop 6
 end select
contains
 integer function sel(s,a,b)
 integer,intent(in)::s,a,b
 if(max(abs(s),abs(a),abs(b))>1)stop 7
 sel=0
 if(s==-1)sel=a
 if(s==1)sel=b
 if(s==0.and.a==b)sel=a
 end function
 integer function app(fn,x)
 integer,intent(in)::fn,x
 app=mod(fn/3**(1-x),3)-1
 end function
 integer function pre(fn,m)
 integer,intent(in)::fn,m
 integer::q
 pre=0
 do q=-1,1
  if(btest(m,app(fn,q)+1))pre=ibset(pre,q+1)
 end do
 end function
 integer function execute(p,env)
 integer,intent(in)::p(:),env(3)
 integer::st(maxp),top,k,i,a,b,s
 top=0
 do i=1,size(p)
  k=p(i)
  select case(k)
  case(0:2)
   top=top+1;st(top)=k-1
  case(3:5)
   top=top+1;st(top)=env(k-2)
  case(6)
   if(top<3)stop 8
   s=st(top-2);a=st(top-1);b=st(top);top=top-2;st(top)=sel(s,a,b)
  case default
   stop 9
  end select
 end do
 if(top/=1)stop 10
 execute=st(1)
 end function
end program
