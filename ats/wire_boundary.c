/*
 * SOVEREIGN LEVIATHAN NODE LICENSE
 * License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
 * SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
 * Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
 */
#include "wire_boundary.h"
#include <limits.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>

enum { FIELD_COUNT = 7, FIELD_MAX = 64, FRAME_MAX = 256 };
struct frame { char field[FIELD_COUNT][FIELD_MAX + 1]; };

static int digit(unsigned char c) { return c >= '0' && c <= '9'; }
static int lowerhex(char c) {
    return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f');
}

static int positive_int(const char *s, int *out) {
    int n = 0;
    if (!s[0] || s[0] == '0') return 0;
    for (; *s; ++s) {
        int d;
        if (*s < '0' || *s > '9') return 0;
        d = *s - '0';
        if (n > (INT_MAX-d)/10) return 0;
        n = n*10+d;
    }
    *out = n;
    return n > 0;
}

int plumb_parse_id(const char *text) {
    int id;
    return positive_int(text, &id) ? id : 0;
}

static int digest_ok(const char *s) {
    size_t i;
    if (strlen(s) != 64) return 0;
    for (i=0; i<64; ++i) if (!lowerhex(s[i])) return 0;
    return 1;
}

static int parse(const char *path, struct frame *out) {
    unsigned char buf[FRAME_MAX+1];
    size_t i, pos=0, n;
    FILE *f = fopen(path, "rb");
    if (!f) return 0;
    n = fread(buf, 1, sizeof buf, f);
    int ok = !ferror(f) && feof(f) && n <= FRAME_MAX;
    if (fclose(f) != 0 || !ok) return 0;
    for (i=0;i<FIELD_COUNT;++i) {
        size_t len=0,j;
        if (pos>=n || !digit(buf[pos]) || buf[pos]=='0') return 0;
        while (pos<n && digit(buf[pos])) {
            len = 10*len + buf[pos++] - '0';
            if (len>FIELD_MAX) return 0;
        }
        if (pos>=n || buf[pos++]!=':' || !len || len>n-pos) return 0;
        for (j=0;j<len;++j) {
            if (buf[pos+j]<32 || buf[pos+j]>126) return 0;
            out->field[i][j]=buf[pos+j];
        }
        out->field[i][len]='\0';
        pos+=len;
    }
    return pos==n;
}

static int bit(const char *s) {
    return (s[0]=='0'||s[0]=='1') && s[1]=='\0';
}

static int bound(const struct frame *f, int d, int e, const char *digest) {
    int id,epoch;
    return strcmp(f->field[0],"PLUMBLINE-004A")==0 &&
        positive_int(f->field[1],&id) && id==d &&
        positive_int(f->field[2],&epoch) && epoch==e &&
        digest_ok(f->field[3]) && strcmp(f->field[3],digest)==0 &&
        bit(f->field[4]) && bit(f->field[5]) && bit(f->field[6]) &&
        (f->field[6][0]=='1') ==
          (f->field[4][0]=='1' && f->field[5][0]=='1');
}

int plumb_check_wire(int datum, int epoch, const char *digest,
                     const char *candidate, const char *reference) {
    struct frame a,b;
    size_t i;
    if (datum<=0 || epoch<=0 || !digest_ok(digest) ||
        !parse(reference,&b) || !bound(&b,datum,epoch,digest) ||
        !parse(candidate,&a) || !bound(&a,datum,epoch,digest)) return 0;
    for (i=0;i<FIELD_COUNT;++i)
        if (strcmp(a.field[i],b.field[i])!=0) return 0;
    return a.field[6][0]=='1';
}
