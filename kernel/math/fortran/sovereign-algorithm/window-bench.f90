! Four arithmetic lanes over paired deterministic fixtures, independent of #81.
program bench
 use iso_fortran_env, only:int64
 use sae_arithmetic
 implicit none
 integer,parameter::groups=32,queries=64
 integer(int64)::g(groups),m(groups),h(groups),t(0:31,groups),tc,ec,r,reference,ex,rng
 integer(int64)::setup(4),work(4),entries(4),peak(4)
 integer::i,j,k,w(groups),st,unit,ios,gi,wi
 character(len=16)::mode
 character(len=1024)::path
 integer(int64)::gg,mm,tt(0:31),prep
 call get_command_argument(1,mode);call get_command_argument(2,path)
 setup=0;work=0;entries=0;peak=0
 do i=1,groups
   g(i)=int(53*i-1000,int64);m(i)=9223372036854775807_int64-int(2*i,int64)
   h(i)=int(mod(i*7,96)+1,int64);w(i)=window_width(h(i))
 enddo
 if(mode=='prepare')then
   open(newunit=unit,file=trim(path),status='new',action='write')
   do i=1,groups
     call make_table(g(i),m(i),w(i),t(:,i),tc,st);if(st/=0)error stop 1
     write(unit,'(*(I0,1X))')i,g(i),m(i),w(i),tc,t(0:2**(w(i)-1)-1,i)
   enddo
   close(unit);stop
 endif
 if(mode/='run')error stop 2
 open(newunit=unit,file=trim(path),status='old',action='read')
 do i=1,groups
   tt=0
   read(unit,*,iostat=ios)gi,gg,mm,wi,prep,tt(0:2**(w(i)-1)-1)
   if(ios/=0.or.gi/=i.or.gg/=g(i).or.mm/=m(i).or.wi/=w(i))error stop 3
   call validate_table(gg,mm,wi,tt,tc,st);if(st/=0.or.tc/=prep)error stop 4
   t(:,i)=tt;setup(4)=setup(4)+tc+prep
   entries(4)=entries(4)+2**(w(i)-1);peak(4)=max(peak(4),int(2**(w(i)-1),int64))
 enddo
 read(unit,*,iostat=ios)gi;if(ios>=0)error stop 5
 close(unit)
 rng=17
 do i=1,groups
   do j=1,queries
     rng=modulo(1664525_int64*rng+1013904223_int64,4294967296_int64)
     ex=rng
     call direct_power(g(i),ex,m(i),reference,ec,st);if(st/=0)error stop 6
     work(1)=work(1)+ec
     do k=2,3
       wi=merge(4,w(i),k==2)
       call make_table(g(i),m(i),wi,tt,tc,st);if(st/=0)error stop 7
       setup(k)=setup(k)+tc;entries(k)=entries(k)+2**(wi-1);peak(k)=max(peak(k),int(2**(wi-1),int64))
       call apply_table(ex,m(i),wi,tt,r,ec,st);if(st/=0.or.r/=reference)error stop 8
       work(k)=work(k)+ec
     enddo
     call apply_table(ex,m(i),w(i),t(:,i),r,ec,st);if(st/=0.or.r/=reference)error stop 9
     work(4)=work(4)+ec
     write(*,'(4(I0,1X),I0)')i,j,ex,w(i),reference
   enddo
 enddo
 do i=1,4
  write(0,'(5(I0,1X),I0)')i,setup(i),work(i),setup(i)+work(i),entries(i),peak(i)
 enddo
end program
