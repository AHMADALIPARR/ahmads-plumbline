# Verify canonical representatives, the clique partition and full power recurrence.
BEGIN{FS=OFS="\t"}
function fail(s){print s > "/dev/stderr";bad=1;exit 1}
FILENAME==ARGV[1]{b["b" $2]=$1;next}
FILENAME==ARGV[2]{
 a=$1;z=$2;s="b" $3;sig[a,z]=s
 if(!(s in rep)||a<ra[s]||(a==ra[s]&&z<rb[s])){rep[s]=1;ra[s]=a;rb[s]=z}
 next
}
FILENAME==ARGV[3]{
 a=$1;z=$2;s=sig[a,z]
 if(s!=("b" $5)||$3!=ra[s]||$4!=rb[s]||(a SUBSEP z) in eq)fail("invalid canonical representative")
 eq[a,z]=1;equivalent++;next
}
FILENAME==ARGV[4]{
 f=$1;a=$2;if(a in member)fail("duplicate family membership")
 for(k in member)if(member[k]==f&&sig[k,a]!=sig[a,k])fail("family not pairwise commuting")
 member[a]=f;familyMembers++;next
}
FILENAME==ARGV[5]{
 a=$1;if(a in done)fail("duplicate power result");done[a]=1
 for(k in visits)delete visits[k]
 r=a;step=1;visits[r]=1
 for(;;){s=sig[a,r];step++;
 if(!(s in b)){if($2!="LEAVES_RADIUS1"||$3!=step||$4!="-")fail("incorrect escape");break}
 r=b[s];if(r in visits){if($2!="CLOSED"||$3!=visits[r]||$4!=step-visits[r])fail("incorrect cycle");break}
 visits[r]=step;if(step>257)fail("power recurrence bound")}
 powers++;next
}
END{if(bad)exit 1;if(equivalent!=65536||familyMembers!=256||powers!=256)fail("incomplete derived structures")
printf "CANONICAL_REPRESENTATIVE_AUDIT\t65536/65536\nCOMMUTING_PARTITION_MEMBERS\t256/256\nPOWER_RECURRENCE_AUDIT\t256/256\n"}
