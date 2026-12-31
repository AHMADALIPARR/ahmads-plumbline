# Plumbline v1: responsibility-specific native targets.
.DEFAULT_GOAL := build
include mk/kernel.mk
include mk/verify.mk
include mk/runtime.mk
