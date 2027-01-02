# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Independent finite minimizer and hold-policy oracle for the locked prototype.
function fail(msg){print msg " at row " NR > "/dev/stderr";bad=1;exit 1}
BEGIN{if(nonminimum==""){print "missing fixture output" > "/dev/stderr";bad=1;exit 1}}
{
  # First independently enumerate the exact expected parameter/state order.
  k=NR-1;m=int(k/99)-16;b=int(k/3)%33-16;old=k%3
  if(NF!=6 || m>32)fail("invalid record")
  neg=16-2*m+4*b;pos=16-2*m-4*b
  mask=(neg<=0&&neg<=pos?1:0)+(0<=neg&&0<=pos?2:0)+(pos<=0&&pos<=neg?4:0)
  unique=(mask==1||mask==2||mask==4)
  target=unique?(mask==1?0:mask==2?1:2):old
  expected=sprintf("%d %d %d %d %d %d",m,b,old,mask,unique,target)
  if($0!=expected)fail("decision or encoding mismatch")
  x=old-1;y=target-1
  if((16-2*m)*y*y-4*b*y>(16-2*m)*x*x-4*b*x)fail("energy increased")
  if(unique)accepted++
  else {
    abstained++
    if(int(mask/(2^old))%2==0){nonminimum_count++;print expected > nonminimum}
  }
}
END{
  if(bad||NR!=4851||accepted!=4704||abstained!=147||nonminimum_count!=48)exit 1
  printf "energy_inequality_rows\t%d\nunique_minima\t%d\nambiguous_minima\t%d\nambiguous_nonminimum_retention\t%d\nenergy_increases\t0\n",NR,accepted,abstained,nonminimum_count
}
