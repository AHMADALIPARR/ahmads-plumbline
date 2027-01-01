# SPDX-License-Identifier: AGPL-3.0-or-later
# Input must be exact pinned upstream VM; output is a build artifact.
BEGIN {
  print "static int run_original(const vanish_image_t *img, execution *ctx, FILE *trace, FILE *errors) {"
  print "  char err[256]; size_t pc;"
}
  /^  for \(pc = 0; pc < img\.ninstrs; pc\+\+\)/ {active=1;count++}
  active {
    if ($0 ~ /vanish_image_free\(&img\)/) next
    gsub(/img\./,"img->")
    gsub(/stack_push\(/,"stack_push(ctx, ")
    gsub(/stack_pop\(\)/,"stack_pop(ctx)")
    gsub(/stack_top\(\)/,"stack_top(ctx)")
    gsub(/stack_free_all\(\)/,"stack_free_all(ctx)")
    sub(/^([[:space:]]*)printf\(/,"        fprintf(trace, ")
    gsub(/fprintf\(stderr,/,"fprintf(errors,")
    print
    if ($0 ~ /const vanish_instr_t \*in = /) {
      print "    if (stack_check(ctx,in->op,errors)) return 1;"
      checked++
    }
    if ($0 ~ /case OP_[A-Z_]+:/) cases++
  }
END { if(count!=1 || checked!=1 || cases!=11)exit 1 }
