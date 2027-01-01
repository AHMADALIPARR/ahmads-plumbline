# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Signature equality only. The operands are ordered outer, inner.
BEGIN { FS=OFS="\t"; nb=nc=0 }
function fail(msg) { print msg > "/dev/stderr"; bad=1; exit 1 }
function bits(s) { return length(s)==32 && s~/^[01]+$/ }
FILENAME==ARGV[1] {
 if (NF!=2 || $1!=nb || !bits($2)) fail("invalid base row")
 if (("b" $2) in unary) fail("duplicate base signature")
 unary["b" $2]=nb; base[nb]=$2; nb++; next
}
{
 if (NF!=3 || $1!=int(nc/256) || $2!=nc%256 || !bits($3)) fail("invalid composition row")
 key="b" $3
 if (!(key in first)) first[key]=$1 OFS $2
 sig[nc]=$3; nc++
}
END {
 if (bad) exit 1
 if (nb!=256 || nc!=65536) fail("incomplete catalog")
 # Identity is the projection to the central bit; no operand is needed.
 for(i=0;i<32;i++) identity=identity (int(i/4)%2)
 if (!(("b" identity) in unary)) fail("missing identity")
 for(i=0;i<nc;i++){
  key="b" sig[i]
  printf "%d\t%d\t",int(i/256),i%256
  if (key=="b" identity) print 0,"-","-",sig[i]
  else if (key in unary) print 1,unary[key],"-",sig[i]
  else print 2,first[key],sig[i]
 }
}
