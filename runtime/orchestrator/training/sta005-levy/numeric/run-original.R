# SPDX-License-Identifier: AGPL-3.0-only
args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)==2)
setwd(args[1])
RNGkind("Mersenne-Twister","Inversion","Rejection")
set.seed(20270102)
source(args[2]) # byte-identical historical script, good and bad run here
for (tag in c("brownian","drift","variance","matched","mismatch")) check(tag)
