! Derivative of SNAPKITTY sovereign-algorithm-engine, original license adjacent.
! Single signed-int64 domain, exact int128 intermediate.
module sae_arithmetic
 use, intrinsic :: iso_fortran_env, only: int64
 implicit none
 private
 integer, parameter :: wide=selected_int_kind(38)
 public :: modexp, modinv
 public :: window_width, make_table, validate_table, apply_table, direct_power
contains
 pure function mul(a,b,m) result(r)
 integer(int64),intent(in)::a,b,m
 integer(int64)::r
 r=int(modulo(int(a,wide)*int(b,wide),int(m,wide)),int64)
 end function
 subroutine modexp(g,e,m,hint,r,status)
 integer(int64),intent(in)::g,e,m,hint
 integer(int64),intent(out)::r
 integer,intent(out)::status
 integer(int64)::q,tbl(0:31),sq
 integer::w,i,j,len,v,k
 status=1;r=0
 if(e<0.or.m<1.or.hint<1)return
 q=hint-1;w=0
 do while(q>0.and.w<6)
   w=w+1;q=ishft(q,-1)
 enddo
 w=max(1,w)
 tbl(0)=modulo(g,m);sq=mul(tbl(0),tbl(0),m)
 do k=1,2**(w-1)-1
  tbl(k)=mul(tbl(k-1),sq,m)
 enddo
 r=modulo(1_int64,m)
 i=bit_size(e)-1
 do while(i>=0)
   if(btest(e,i))exit
   i=i-1
 enddo
 do while(i>=0)
  if(.not.btest(e,i))then
    r=mul(r,r,m);i=i-1
  else
    len=min(w,i+1)
    do while(.not.btest(e,i-len+1))
      len=len-1
    enddo
    v=0
    do j=0,len-1
      v=2*v+merge(1,0,btest(e,i-j))
    enddo
    do k=1,len
      r=mul(r,r,m)
    enddo
    r=mul(r,tbl((v-1)/2),m);i=i-len
  endif
 enddo
 status=0
 end subroutine
 subroutine modinv(x,m,r,status)
 integer(int64),intent(in)::x,m
 integer(int64),intent(out)::r
 integer,intent(out)::status
 integer(wide)::a,b,u,v,q,t
 r=0;status=1
 if(m<2)return
 a=int(m,wide);b=modulo(int(x,wide),a)
 u=0;v=1
 do while(b/=0)
   q=a/b;t=a-q*b;a=b;b=t
   t=u-q*v;u=v;v=t
 enddo
 status=2
 if(a/=1)return
 r=int(modulo(u,int(m,wide)),int64);status=0
 end subroutine
 pure integer function window_width(hint) result(w)
 integer(int64),intent(in)::hint
 integer(int64)::q
 w=0
 if(hint<1)return
 q=hint-1
 do while(q>0.and.w<6)
   w=w+1;q=ishft(q,-1)
 enddo
 w=max(1,w)
 end function
 subroutine make_table(g,m,w,t,cnt,status)
 integer(int64),intent(in)::g,m
 integer,intent(in)::w
 integer(int64),intent(out)::t(0:31),cnt
 integer,intent(out)::status
 integer(int64)::sq
 integer::j
 t=0;cnt=0;status=1
 if(m<1.or.w<1.or.w>6)return
 t(0)=modulo(g,m)
 if(w>1)then
   sq=mul(t(0),t(0),m);cnt=1
   do j=1,2**(w-1)-1
     t(j)=mul(t(j-1),sq,m);cnt=cnt+1
   enddo
 endif
 status=0
 end subroutine
 subroutine validate_table(g,m,w,t,cnt,status)
 integer(int64),intent(in)::g,m,t(0:31)
 integer,intent(in)::w
 integer(int64),intent(out)::cnt
 integer,intent(out)::status
 integer(int64)::expected(0:31)
 call make_table(g,m,w,expected,cnt,status)
 if(status/=0)return
 if(any(expected/=t))status=2
 end subroutine
 subroutine apply_table(e,m,w,t,r,cnt,status)
 integer(int64),intent(in)::e,m,t(0:31)
 integer,intent(in)::w
 integer(int64),intent(out)::r,cnt
 integer,intent(out)::status
 integer::i,len,j,v
 cnt=0;r=0;status=1
 if(e<0.or.m<1.or.w<1.or.w>6)return
 if(any(t<0).or.any(t>=m))return
 r=modulo(1_int64,m);i=bit_size(e)-1
 do while(i>=0)
   if(btest(e,i))exit
   i=i-1
 enddo
 do while(i>=0)
  if(.not.btest(e,i))then
   r=mul(r,r,m);cnt=cnt+1;i=i-1
  else
   len=min(w,i+1)
   do while(.not.btest(e,i-len+1))
    len=len-1
   enddo
   v=0
   do j=0,len-1
    v=2*v+merge(1,0,btest(e,i-j))
    r=mul(r,r,m);cnt=cnt+1
   enddo
   r=mul(r,t((v-1)/2),m);cnt=cnt+1;i=i-len
  endif
 enddo
 status=0
 end subroutine
 subroutine direct_power(g,e,m,r,cnt,status)
 integer(int64),intent(in)::g,e,m
 integer(int64),intent(out)::r,cnt
 integer,intent(out)::status
 integer::i
 r=0;cnt=0;status=1
 if(e<0.or.m<1)return
 r=modulo(1_int64,m);i=bit_size(e)-1
 do while(i>=0)
   if(btest(e,i))exit
   i=i-1
 enddo
 do while(i>=0)
   r=mul(r,r,m);cnt=cnt+1
   if(btest(e,i))then
     r=mul(r,modulo(g,m),m);cnt=cnt+1
   endif
   i=i-1
 enddo
 status=0
 end subroutine
end module
