# SPDX-License-Identifier: AGPL-3.0-only
# Synthetic dyadic inputs only, unrelated to physical measurement.
args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)==1)
dir.create(args[1], recursive=TRUE)
setwd(args[1])
dir.create("out")
options(digits=17)
RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(20270101)
n <- 128L
k <- 64L
dt <- 1/64
T_end <- k*dt
# Round normal reference increments to exact dyadics; these are not exact
# continuous Gaussian samples after rounding.
W <- round(matrix(rnorm(n*k), n, k)*sqrt(dt)*4096)/4096
L <- outer(seq_len(n), seq_len(k), function(i,j) 1 + ((i+j) %% 2)/2)
dY <- W + 2*L*dt
matched <- dY - 2*L*dt
mismatch <- dY - L*dt
stopifnot(identical(W, matched), identical(mismatch, W+L*dt))
tags <- list(brownian=W,drift=W+1.5*dt,variance=2*W,matched=matched,mismatch=mismatch)
write.table(matrix(c(T_end,dt),1), "out/meta.csv", sep=",", row.names=FALSE,col.names=FALSE)
emit <- function(tag,dW) {
  write.table(dW, sprintf("out/%s_dW.csv",tag), sep=",", row.names=FALSE,col.names=FALSE)
  write.table(L, sprintf("out/%s_L.csv",tag), sep=",", row.names=FALSE,col.names=FALSE)
}
for (tag in names(tags)) emit(tag,tags[[tag]])
emit("good", matched); emit("bad", mismatch)
write.table(dY, "out/dY.csv",sep=",",row.names=FALSE,col.names=FALSE)
# Separate bounded native parity lane: first 16 paths, first 16 ticks.
dir.create("bounded")
for (tag in names(tags)) {
  write.table(tags[[tag]][1:16,1:16],sprintf("bounded/%s_dW.csv",tag),sep=",",row.names=FALSE,col.names=FALSE)
  write.table(L[1:16,1:16],sprintf("bounded/%s_L.csv",tag),sep=",",row.names=FALSE,col.names=FALSE)
}
write.table(dY[1:16,1:16],"bounded/dY.csv",sep=",",row.names=FALSE,col.names=FALSE)
