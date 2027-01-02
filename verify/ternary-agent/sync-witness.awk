# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Separate bounded witness for simultaneous updates against the same input.
function en(x,y){return (16-2*m1)*x*x-4*b1*x+(16-2*m2)*y*y-4*b2*y-j*x*y}
NR==1{
 if($1!=1||$2!=2||$4!=1||$12!=0||$13!=1)exit 1
 j=$3;x=$6;y=$7;m1=$8;m2=$9;b1=$10;b2=$11
 for(q=-1;q<=1;q++){a=en(q,y);b=en(x,q);if(q==-1||a<am){am=a;ap=q;ac=1}else if(a==am)ac++;if(q==-1||b<bm){bm=b;bp=q;bc=1}else if(b==bm)bc++}
 if(ac!=1||bc!=1||en(ap,bp)<=en(x,y))exit 1
 printf "1 %d %d %d,%d %d,%d\n",en(x,y),en(ap,bp),x,y,ap,bp;exit
}
