# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# First 16 terminal signs calibrate one Bernoulli probability. The scorer
# receives held-out signs only after the probability record is frozen.
BEGIN{FS=OFS="\t"}
mode=="predict" {if(NF!=2||$2!~/^[01]$/)exit 1;n++;s+=$2}
mode=="score" && NR==FNR {if(NF!=3||$1!="P")exit 1;a=$2;b=$3;next}
mode=="score" {if(NF!=2||$2!~/^[01]$/||b<=0)exit 1;e=a-b*$2;ss+=e*e;z=1-2*$2;null+=z*z;n++;s+=$2}
END{
 if(mode=="predict"){if(n!=16)exit 1;print "P",s+0,n}
 else if(mode=="score"){if(n!=112)exit 1;print "STOCHASTIC_HOLDOUT",n;print "POSITIVE_TERMINAL_SIGNS",s+0;print "EMPIRICAL_BRIER",ss "/" (b*b*n);print "FAIR_BRIER",null "/" (4*n)}
 else exit 1
}
