function abs(x){return x<0?-x:x}
NR==FNR{nf[FNR]=NF;for(i=1;i<=NF;i++)ref[FNR,i]=$i;count=FNR;next}
{
 if(NF!=nf[FNR])exit 1;
 for(i=1;i<=3;i++)if($i!=ref[FNR,i])exit 1;
 for(i=4;i<=NF;i++){scale=abs(ref[FNR,i]);if(scale<1)scale=1;d=abs($i-ref[FNR,i])/scale;if(d>1e-12)exit 1;if(d>max)max=d;components++}
}
END{if(FNR!=count||count!=512||components!=4608)exit 1;printf "metric_and_thermo_rows=%d\ncomponents=%d\nmax_scaled_error=%.17g\n",count,components,max}
