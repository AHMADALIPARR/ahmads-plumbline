/*
 * SOVEREIGN LEVIATHAN NODE LICENSE
 * License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
 * SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
 * Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
 */
#define _POSIX_C_SOURCE 200809L
#include "transaction.h"
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

static int dirfd = -1, lockfd = -1, parentfd = -1, ready, initializing;
static int totals[8];
static char pending[PATH_MAX];

void plumb_abort(void) {
    if (pending[0]) { unlink(pending); pending[0] = '\0'; }
    if (lockfd >= 0) { close(lockfd); lockfd = -1; }
    if (dirfd >= 0) { close(dirfd); dirfd = -1; }
    if (parentfd >= 0) { close(parentfd); parentfd = -1; }
    ready = 0;
    initializing = 0;
}

static int fail(void) { plumb_abort(); return 0; }

static int join(char *out, size_t n, const char *a, const char *b) {
    int k = snprintf(out,n,"%s/%s",a,b);
    return k > 0 && (size_t)k < n;
}

static int hex64(const char *s) { return strlen(s)==64 && strspn(s,"0123456789abcdef")==64; }

static int check_object(const char *planner, const char *path, const char *digest) {
    pid_t pid=fork();
    if (pid==0) {
        execl(planner,planner,"object",path,digest,(char *)0);
        _exit(127);
    }
    if (pid<0) return 0;
    int status;
    pid_t w;
    do { w=waitpid(pid,&status,0); } while (w<0 && errno==EINTR);
    return w==pid && WIFEXITED(status) && WEXITSTATUS(status)==0;
}

static int save_object(const char *planner, const char *dir, const char *digest, const char *source) {
    char objects[PATH_MAX], tmp[PATH_MAX], name[PATH_MAX], buf[8192];
    struct stat st;
    if (!hex64(digest) || !join(objects,sizeof objects,dir,"objects") ||
        !join(name,sizeof name,objects,digest) ||
        !join(tmp,sizeof tmp,objects,".object.XXXXXX")) return 0;
    int objfd=open(objects,O_RDONLY|O_DIRECTORY|O_CLOEXEC|O_NOFOLLOW);
    if (objfd<0) return 0;
    int src=open(source,O_RDONLY|O_CLOEXEC|O_NOFOLLOW);
    int dst=-1, ok=0;
    if (src<0 || fstat(src,&st)!=0 || !S_ISREG(st.st_mode) || st.st_size>1048576) goto done;
    dst=mkstemp(tmp);
    if (dst<0) goto done;
    size_t total=0;
    for (;;) {
        ssize_t n=read(src,buf,sizeof buf);
        if (n<0 && errno==EINTR) continue;
        if (n<0 || total+(size_t)n>1048576) goto done;
        if (n==0) break;
        total+=(size_t)n;
        size_t off=0;
        while (off<(size_t)n) {
            ssize_t w=write(dst,buf+off,(size_t)n-off);
            if (w<0 && errno==EINTR) continue;
            if (w<=0) goto done;
            off+=(size_t)w;
        }
    }
    if (fsync(dst)!=0 || !check_object(planner,tmp,digest)) goto done;
    if (link(tmp,name)!=0 && errno!=EEXIST) goto done;
    if (fsync(objfd)!=0) goto done;
    ok=1;
done:
    if (dst>=0) { close(dst); unlink(tmp); }
    if (src>=0) close(src);
    close(objfd);
    return ok;
}

static int parse_totals(char *s) {
    for (int i=0;i<8;i++) {
        char *end;
        errno=0;
        long n=strtol(s,&end,10);
        if (end==s || errno || n<0 || n>10000) return 0;
        if (i<7 ? *end!=' ' : *end!='\n') return 0;
        totals[i]=(int)n;
        s=end+1;
    }
    return *s=='\0';
}

static int run_plan(const char *program, const char *journal,
                    const char *registry, const char *op,
                    const char *id, const char *epoch, const char *digest,
                    const char *aux, const char *candidate, const char *reference) {
    int p[2], status;
    char output[160];
    size_t used=0;
    if (pipe(p)!=0) return 0;
    pid_t pid=fork();
    if (pid==0) {
        close(p[0]);
        if (dup2(p[1],STDOUT_FILENO)<0) _exit(126);
        close(p[1]);
        execl(program,program,"plan",journal,pending,registry,op,id,epoch,digest,aux,candidate,reference,(char *)0);
        _exit(127);
    }
    close(p[1]);
    if (pid<0) { close(p[0]); return 0; }
    for (;;) {
        ssize_t n=read(p[0],output+used,sizeof output-1-used);
        if (n<0 && errno==EINTR) continue;
        if (n<0) { used=sizeof output-1; break; }
        if (n==0) break;
        used+=(size_t)n;
        if (used==sizeof output-1) break;
    }
    close(p[0]);
    pid_t w;
    do { w=waitpid(pid,&status,0); } while (w<0 && errno==EINTR);
    if (w!=pid || used==sizeof output-1 || !WIFEXITED(status) || WEXITSTATUS(status)!=0) return 0;
    output[used]='\0';
    return parse_totals(output);
}

int plumb_prepare(const char *root, const char *planner, const char *registry,
                  const char *op, const char *id, const char *epoch,
                  const char *digest, const char *aux, const char *payload, const char *candidate, const char *reference) {
    struct stat st;
    char journal[PATH_MAX], dir[PATH_MAX];
    int initial=strcmp(op,"init")==0;
    if (ready || dirfd>=0 || strlen(registry)!=64 ||
        strspn(registry,"0123456789abcdef")!=64 ||
        !join(dir,sizeof dir,root,registry) ||
        !join(journal,sizeof journal,dir,"journal")) return 0;
    parentfd=open(root,O_RDONLY|O_DIRECTORY|O_CLOEXEC|O_NOFOLLOW);
    if (parentfd<0 || fstat(parentfd,&st)!=0 || st.st_uid!=geteuid() ||
        (st.st_mode&077)!=0) return fail();
    if (initial && mkdirat(parentfd,registry,0700)!=0) return fail();
    dirfd=open(dir,O_RDONLY|O_DIRECTORY|O_CLOEXEC|O_NOFOLLOW);
    if (dirfd<0 || fstat(dirfd,&st)!=0 || st.st_uid!=geteuid() ||
        (st.st_mode&077)!=0) return fail();
    lockfd=openat(dirfd,"lock",O_RDWR|O_CREAT|O_NOFOLLOW|O_CLOEXEC,0600);
    if (lockfd<0 || fstat(lockfd,&st)!=0 || !S_ISREG(st.st_mode)) return fail();
    int rc;
    do { rc=flock(lockfd,LOCK_EX); } while (rc!=0 && errno==EINTR);
    if (rc!=0) return fail();
    rc=fstatat(dirfd,"journal",&st,AT_SYMLINK_NOFOLLOW);
    if (initial ? (rc==0 || errno!=ENOENT) : (rc!=0 || !S_ISREG(st.st_mode))) return fail();
    if (initial && (mkdirat(dirfd,"objects",0700)!=0 || fsync(dirfd)!=0)) return fail();
    if (strcmp(op,"issue")==0 || strcmp(op,"commit")==0 || strcmp(op,"restore")==0) {
        if (!save_object(planner,dir,digest,payload) || !save_object(planner,dir,aux,reference)) return fail();
    }
    if (!join(pending,sizeof pending,dir,".next.XXXXXX")) { pending[0]='\0'; return fail(); }
    int fd=mkstemp(pending);
    if (fd<0) { pending[0]='\0'; return fail(); }
    if (close(fd)!=0 || !run_plan(planner,journal,registry,op,id,epoch,digest,aux,candidate,reference)) return fail();
    ready=1;
    initializing=initial;
    return 1;
}

int plumb_count(int index) { return ready && index>=0 && index<8 ? totals[index] : -1; }

#ifdef PLUMBLINE_TEST_FAULTS
static void crash_at(const char *stage) {
    const char *fault=getenv("PLUMBLINE_TEST_CRASH");
    if (fault && strcmp(fault,stage)==0) _exit(77);
}
#else
static void crash_at(const char *stage) { (void)stage; }
#endif

static int read_at(int fd, char *buf, size_t count, off_t offset) {
    size_t done=0;
    while (done<count) {
        ssize_t n=pread(fd,buf+done,count-done,offset+(off_t)done);
        if (n<0 && errno==EINTR) continue;
        if (n<=0) return 0;
        done+=(size_t)n;
    }
    return 1;
}

static int prefix_ok(int next) {
    struct stat a,b;
    char left[8192],right[8192];
    int old=openat(dirfd,"journal",O_RDONLY|O_NOFOLLOW|O_CLOEXEC);
    off_t start=0;
    int ok=0;
    if (old<0 && (!initializing || errno!=ENOENT)) return 0;
    if (old>=0) {
        if (initializing || fstat(old,&a)!=0 || !S_ISREG(a.st_mode)) goto out;
        start=a.st_size;
    }
    if (fstat(next,&b)!=0 || !S_ISREG(b.st_mode) || b.st_size<=start ||
        b.st_size>4000000 || b.st_size-start>2048) goto out;
    for (off_t p=0;p<start;) {
        size_t n=(start-p>(off_t)sizeof left)?sizeof left:(size_t)(start-p);
        if (!read_at(old,left,n,p) || !read_at(next,right,n,p) || memcmp(left,right,n)!=0) goto out;
        p+=(off_t)n;
    }
    size_t tail=(size_t)(b.st_size-start);
    if (!read_at(next,right,tail,start) || right[tail-1]!='\n') goto out;
    for (size_t p=0;p+1<tail;p++) if (right[p]=='\n' || right[p]=='\0') goto out;
    ok=1;
out:
    if (old>=0) close(old);
    return ok;
}

int plumb_publish(void) {
    if (!ready) return 0;
    int fd=open(pending,O_RDONLY|O_NOFOLLOW|O_CLOEXEC);
    if (fd<0) return fail();
    int ok=prefix_ok(fd) && fsync(fd)==0;
    if (close(fd)!=0 || !ok) return fail();
    crash_at("before_rename");
    const char *base=strrchr(pending,'/');
    if (!base || renameat(dirfd,base+1,dirfd,"journal")!=0) return fail();
    pending[0]='\0';
    crash_at("after_rename");
    if (fsync(dirfd)!=0 || (parentfd>=0 && fsync(parentfd)!=0)) {
        plumb_abort();
        return -1;
    }
    crash_at("after_sync");
    plumb_abort();
    return 1;
}
