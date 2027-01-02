/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
/* A prior-program cache address is derived only from a uniquely inferred
 * semantic signature. It is not a rule-number hint, label or proof. */
static int binary_index[256], ternary_index[2187];
static int signature_index(char f,const char *s) {
    CHECK((f=='B'||f=='T') && valid_sig(f,s));
    int v=0;
    for(int i=classes(f)-1;i>=0;i--) v=v*base(f)+(s[i]-'0');
    CHECK(v>=0 && v<(f=='B'?256:2187));
    return v;
}
static void index_cache(void) {
    for(int i=0;i<ncached;i++) {
        const Program *p=&cache[i];
        int k=signature_index(p->family,p->sig);
        int *entry=p->family=='B'?&binary_index[k]:&ternary_index[k];
        CHECK(!*entry);*entry=i+1;
    }
}
static int indexed_lookup(char f,const char *sig,Program *p,int *got,int *hit) {
    /* No prior exists for the held-out Life grammar. */
    if(f=='L') { if(!pay(1))return 0;lookups++;return 1; }
    /* Charge signature validation, digit accumulation and index read. */
    int n=2*classes(f)+1;
    if(!pay(n))return 0;lookups+=n;
    int k=signature_index(f,sig);
    int entry=f=='B'?binary_index[k]:ternary_index[k];
    if(!entry)return 1;
    CHECK(entry>0&&entry<=ncached);
    Program *q=&cache[entry-1];
    CHECK(q->family==f&&!strcmp(q->sig,sig));
    if(!pay(q->nn+q->nr))return 0;
    *p=*q;*got=1;*hit=1;return 1;
}
