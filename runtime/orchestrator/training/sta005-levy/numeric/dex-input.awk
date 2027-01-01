# SPDX-License-Identifier: AGPL-3.0-only
BEGIN {FS=","; print "def integers() -> (Fin " n ")=>(Fin " k ")=>Int = ["}
{
 if (NF!=k || NR>n) exit 1
 printf "["
 for(j=1;j<=NF;j++){
  x=$j*4096; r=int(x+(x>=0?0.5:-0.5))
  if (x-r>1e-7 || r-x>1e-7) exit 1
  printf "%s%d",(j>1?", ":""),r
 }
 printf "]%s\n",(NR<n?",":"")
}
END {if(NR!=n) exit 1; print "]"}
