! SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
program coupling
 implicit none
 integer,parameter :: maxn=8,maxe=28,maxs=32
 integer :: id,n,j,ne,ns,stat,ids,lane,flip,t,i,u,k,q,mask,nm,status,cj,sgn,before,after,local,best
 integer :: x(maxn),m(maxn),b(maxn),initial(maxn),old(maxn),a(maxe),z(maxe),order(maxs),draw(maxs)
 integer :: vals(-1:1),mins(3),adj(maxn,maxn)
 character(len=4096) :: line
 ids=0
 do
  read(*,'(a)',iostat=stat)line
  if(stat<0)exit
  if(stat/=0)stop 1
  read(line,*,iostat=stat)id,n,j,ne,ns
  if(stat/=0)stop 2
  if(id/=ids+1.or.n<2.or.n>maxn.or.abs(j)>8.or.ne<0.or.ne>maxe.or.ns/=4*n)stop 3
  ids=id
  read(line,*,iostat=stat)id,n,j,ne,ns,initial(:n),m(:n),b(:n),(a(k),z(k),k=1,ne),order(:ns),draw(:ns)
  if(stat/=0)stop 4
  if(any(abs(initial(:n))>1).or.any(m(:n)<-16).or.any(m(:n)>32).or.any(abs(b(:n))>16))stop 5
  adj=0
  do k=1,ne
   if(a(k)<0.or.a(k)>=z(k).or.z(k)>=n)stop 6
   if(adj(a(k)+1,z(k)+1)/=0)stop 7
   adj(a(k)+1,z(k)+1)=1;adj(z(k)+1,a(k)+1)=1
  end do
  if(any(order(:ns)<0).or.any(order(:ns)>=n).or.any(draw(:ns)<0).or.any(draw(:ns)>5))stop 8
  do lane=0,2
   cj=0
   if(lane==2)cj=j
   do flip=0,1
    sgn=1-2*flip;x(:n)=sgn*initial(:n)
    do t=1,ns
     old(:n)=x(:n);i=order(t)+1;u=draw(t)
     if(flip==1)u=5-u
     local=dot_product(adj(i,:n),x(:n))
     do q=-1,1
      vals(q)=(16-2*m(i))*q*q-(4*sgn*b(i)+cj*local)*q
     end do
     best=minval(vals);mask=0;nm=0
     do q=-1,1
      if(vals(q)==best)then
       mask=ibset(mask,q+1);nm=nm+1;mins(nm)=q
      end if
     end do
     status=2
     if(nm==1)status=1
     if(nm/=1.and.lane==0)status=0
     before=potential(old)
     if(status/=0)x(i)=mins(mod(u,nm)+1)
     after=potential(x)
     if(after>before.or.any(abs(x(:n))>1))stop 9
     write(*,'(i0,11(1x,i0),1x)',advance='no')id,lane,flip,t-1,i-1,u,mask,status,old(i),x(i),before,after
     call vector(old);write(*,'(a)',advance='no')' ';call vector(x);write(*,*)
    end do
   end do
  end do
 end do
 if(ids==0)stop 10
contains
 integer function potential(xx)
 integer,intent(in)::xx(maxn)
 ! Independent dense symmetric adjacency representation; sum counts each edge twice.
 potential=sum((16-2*m(:n))*xx(:n)**2-4*sgn*b(:n)*xx(:n))- &
      cj*dot_product(xx(:n),matmul(adj(:n,:n),xx(:n)))/2
 end function
 subroutine vector(xx)
 integer,intent(in)::xx(maxn)
 integer::r
 do r=1,n
  if(r>1)write(*,'(a)',advance='no')','
  write(*,'(i0)',advance='no')xx(r)
 end do
 end subroutine
end program
