! Computational prototype; independent integer energy evaluation.
program agent
  implicit none
  integer,parameter::q=16
  integer::m,b,old,x,i,j,k,t,d,c,p,z,rev,best,next,status,e(-1:1)
  integer::a(5),v,w
  do i=0,3
    do j=0,3
      do k=-2,1
        if(i>=3.or.j>=3.or.k< -1) cycle
        t=i+j-2+k
        c=0
        if(t>1)c=1
        if(t< -1)c=-1
        d=t-3*c+1
        if(d<0.or.d>2.or.t/=d-1+3*c) stop 1
      end do
    end do
  end do
  do p=0,242
    v=p
    do i=1,5
      a(i)=mod(v,3);v=v/3
    end do
    w=0
    do i=5,1,-1
      w=3*w+a(i)
    end do
    if(w/=p)stop 2
  end do
  do m=-q,2*q
    do b=-q,q
      do x=-1,1
        e(x)=(q-2*m)*x**4-4*b*x
      end do
      best=minval(e);z=0;rev=0
      do x=-1,1
        if(e(x)==best) z=ibset(z,x+1)
        if(e(-x)==best) rev=ibset(rev,x+1)
      end do
      if(rev/=ior(ior(ishft(iand(z,1),2),iand(z,2)),ishft(iand(z,4),-2)))stop 3
      if(b==0)then
        if(2*m<q.and.z/=2)stop 4
        if(2*m==q.and.z/=7)stop 5
        if(2*m>q.and.z/=5)stop 6
      end if
      do old=0,2
        next=old;status=0
        if(popcnt(z)==1)then
          status=1
          do i=0,2
            if(btest(z,i))next=i
          end do
        end if
        write(*,'(i0,5(1x,i0))')m,b,old,z,status,next
      end do
    end do
  end do
end program
