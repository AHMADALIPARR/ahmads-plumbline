function abs(x){return x<0?-x:x}
NR==FNR{if(NF!=1004)exit 1;for(i=1;i<=NF;i++)ref[FNR,i]=$i;rows=FNR;next}
{
 if(NF!=1004||FNR>rows)exit 1;
 for(i=1;i<=3;i++)if($i!=ref[FNR,i])exit 1;
 norm=0
 for(i=4;i<=NF;i++){
   d=abs($i-ref[FNR,i]);scale=abs(ref[FNR,i]);if(scale<1)scale=1
   if(d>1e-12*scale)exit 1;
   if(d/scale>max)max=d/scale
   if(i>4)norm+=$i*$i;
 }
 if(abs(norm-1)>1e-12)exit 1;
 if(abs(norm-1)>maxnorm)maxnorm=abs(norm-1)
}
END{if(FNR!=rows||rows!=512)exit 1;printf "retry_rows=%d\nnormalized_amplitude_components=%d\nmax_scaled_error=%.17g\nmax_norm_error=%.17g\n",rows,rows*1000,max,maxnorm}
