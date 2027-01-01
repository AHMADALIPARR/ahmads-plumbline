# SPDX-License-Identifier: AGPL-3.0-only
# Full precision parity adapter, reproducing original check() formulas.
args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)==1)
setwd(args[1])
options(digits=17)
tags <- c("brownian","drift","variance","matched","mismatch")
z <- function(x, mu=0) (mean(x)-mu)/(sd(x)/sqrt(length(x)))
report <- function(prefix, T_end) {
  paths <- NULL; summaries <- NULL
  for (tag in tags) {
    dW <- as.matrix(read.csv(sprintf("%s/%s_dW.csv",prefix,tag),header=FALSE))
    L <- as.matrix(read.csv(sprintf("%s/%s_L.csv",prefix,tag),header=FALSE))
    W <- rowSums(dW); QV <- rowSums(dW^2)
    S <- rowSums(L*dW)
    Wpre <- t(apply(dW,1,cumsum))-dW
    S2 <- rowSums(Wpre*dW)
    stopifnot(all(W^2-QV==2*S2))
    x <- as.vector(dW)/sqrt(1/64)
    summaries <- rbind(summaries,c(mean(QV),z(W),z(W^2,T_end),z(S),z(S2),mean(x^4)/mean(x^2)^2))
    col <- data.frame(tag=tag,path=seq_len(nrow(dW)),W=W,QV=QV,S=S,S2=S2,m2=rowSums(dW^2)*64/ncol(dW),m4=rowSums(dW^4)*4096/ncol(dW))
    for (j in seq_len(ncol(Wpre))) col[[paste0("pre",j)]] <- Wpre[,j]
    paths <- rbind(paths,col)
  }
  write.table(cbind(tag=tags,as.data.frame(summaries)),paste0(prefix,"-summary-r.tsv"),sep="\t",row.names=FALSE,col.names=FALSE,quote=FALSE)
  write.table(paths,paste0(prefix,"-paths-r.tsv"),sep="\t",row.names=FALSE,col.names=FALSE,quote=FALSE)
}
report("out",1)
report("bounded",1/4)
file.copy("out-summary-r.tsv","summary-r.tsv",overwrite=TRUE)
# Running sum/left endpoint and exact dyadic path equality unchanged.
