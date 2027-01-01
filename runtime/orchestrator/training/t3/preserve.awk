# Check every T2 width-23 output against the exact radius-two signature
# and retain each original noncommuting witness in the private T3 shard.
BEGIN{FS=OFS="\t"}
function idx(s,   i,n){n=0;for(i=1;i<=length(s);i++)n=2*n+substr(s,i,1);return n+1}
function fail(s){print s > "/dev/stderr";bad=1;exit 1}
FILENAME==ARGV[1]{rule[$2]=$1;next}
FILENAME==ARGV[2]{sig[$1,$2]=$3;next}
FILENAME==ARGV[3]{inner[$1]=rule[$2];outer[$1]=rule[$3];ids[rule[$2],rule[$3]]=$1;next}
$2==0{seed[$1]=$3;next}
$2==1{
 a=outer[$1];b=inner[$1];s=seed[$1];n=length(s);expected=""
 for(i=0;i<n;i++){p="";for(d=-2;d<=2;d++)p=p substr(s,((i+d+n)%n)+1,1);expected=expected substr(sig[a,b],idx(p),1)}
 if(("b" expected)!=("b" $4))fail("T2 ring contradicts exact signature")
 final[$1]=$4;rings++;next
}
END{
 if(bad)exit 1;if(rings!=65536)fail("T2 ring count")
 for(a=0;a<256;a++)for(b=a+1;b<256;b++){
  x=ids[a,b];y=ids[b,a];same=(final[x]==final[y]);exactSame=(("b" final[x])==("b" final[y]));comm=(("b" sig[a,b])==("b" sig[b,a]));if(!exactSame)exactSeedDifferences++
  if(!same){if(comm)fail("lost T2 counterexample");old++;print a,b,seed[x],final[x],final[y] > out "/prior-witnesses.tsv"}
  else {candidates++;if(comm)qualified++;else refuted++;if(!exactSame)newSeedDifferences++;print a,b,(comm?"COMMUTES":"NONCOMMUTES") > out "/remaining.tsv"}
 }
 if(old!=31020||candidates!=1620)fail("T2 classification count")
 printf "T2_PAIR_RING_READBACK\t%d/65536\nPRIOR_NONCOMMUTING_WITNESSES_PRESERVED\t%d/31020\nREMAINING_CANDIDATES\t%d\nREMAINING_GENUINELY_COMMUTING\t%d\nREMAINING_REFUTED\t%d\nEXACT_WIDTH23_ORDER_DIFFERENCES\t%d\nADDITIONAL_EXACT_SEED_DIFFERENCES\t%d\n",rings,old,candidates,qualified,refuted,exactSeedDifferences,newSeedDifferences
}
