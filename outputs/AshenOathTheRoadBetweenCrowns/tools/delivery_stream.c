/* Zstandard uses static workspaces here. No allocator or host calls. */
#include <stdint.h>
#include <stddef.h>
#define ZSTD_STATIC_LINKING_ONLY
#include "zstd.h"

void *memcpy(void *restrict d, const void *restrict s, size_t n) {
    return __builtin_memcpy(d,s,n);
}
void *memmove(void *d, const void *s, size_t n) {
    return __builtin_memmove(d,s,n);
}
void *memset(void *d, int v, size_t n) {
    return __builtin_memset(d,v,n);
}
int memcmp(const void *a, const void *b, size_t n) {
    const uint8_t *x=a, *y=b;
    for (size_t i=0; i<n; ++i) if (x[i]!=y[i]) return (int)x[i]-(int)y[i];
    return 0;
}
void *malloc(size_t n) { (void)n; return NULL; }
void *calloc(size_t n, size_t s) { (void)n; (void)s; return NULL; }
void free(void *p) { (void)p; }

typedef uint8_t u8;
typedef uint16_t u16;
typedef uint32_t u32;
typedef int32_t i32;
typedef uint64_t u64;
typedef int64_t i64;
extern unsigned char __heap_base;
#define API __attribute__((visibility("default")))
/* The pinned wasm32 Zstd build needs 1,300,016 bytes for the largest
 * supported compression level (1-3), and 95,808 for decompression.
 * They never run concurrently. Round up to a whole WebAssembly page. */
static u64 aligned_workspace[20 * 65536 / sizeof(u64)];
API u32 heap(void) { return (u32)(uintptr_t)&__heap_base; }

static u32 word(const u8 *p) { u32 w; memcpy(&w,p,4);return w; }
static void put(u8 *p, u32 w) { memcpy(p,&w,4); }

/* Encode a normal Godot compressed file for the virtual filesystem.
 * Match the block count convention even at exact multiples. */
static u8 block_out[ZSTD_COMPRESSBOUND(1048576)];
static u32 encode_native(ZSTD_CCtx *ctx, u8 *dst, u32 cap, const u8 *src, u32 length, u32 level) {
    if (level==4) {
        /* Preserve version, uncompressed size and every tokenizer byte. */
        if (length<=12 || word(src)!=0x43534447u || word(src+8)!=length-12 ||
            length-12>1048576 || cap<12) return 0;
        size_t n=ZSTD_compressCCtx(ctx,block_out,sizeof(block_out),src+12,length-12,2);
        if (ZSTD_isError(n) || n>cap-12) return 0;
        memcpy(dst,src,12);
        memcpy(dst+12,block_out,n);
        return (u32)n+12;
    }
    if (length<5 || word(src)!=0x43525352u || level<1 || level>3) return 0;
    length-=4;
    src+=4;
    u32 block = length+1 < 1048576 ? length+1 : 1048576;
    u32 n=length/block+1, pos=16+4*n;
    if (cap<pos+4) return 0;
    put(dst,0x43435352u);
    put(dst+4,2); put(dst+8,block);put(dst+12,length);
    for (u32 i=0;i<n;i++) {
        u32 bytes=length<block ? length : block;
        size_t len=ZSTD_compressCCtx(ctx,block_out,sizeof(block_out),src,bytes,(int)level);
        if (ZSTD_isError(len) || len>cap-pos-4) return 0;
        memcpy(dst+pos,block_out,len);
        put(dst+16+4*i,len);
        pos+=len;
        src+=bytes;
        length-=bytes;
    }
    put(dst+pos,0x43435352u);
    return pos+4;
}

API u32 native(u8 *dst, u32 cap, const u8 *src, u32 length, u32 level) {
    ZSTD_CCtx *ctx=ZSTD_initStaticCCtx(aligned_workspace,sizeof(aligned_workspace));
    return ctx ? encode_native(ctx,dst,cap,src,length,level) : 0;
}

API u32 unpack(u8 *dst, u32 size, const u8 *src,u32 bytes) {
    ZSTD_DCtx *ctx=ZSTD_initStaticDCtx(aligned_workspace,sizeof(aligned_workspace));
    if (!ctx) return 0;
    size_t result=ZSTD_decompressDCtx(ctx,dst,size,src,bytes);
    return !ZSTD_isError(result) && result==size;
}

/* AOZ1 is a reversible transfer representation, never mounted by Godot.
 * All sizes and offsets that come from a stream are validated before use.
 * The caller supplies disjoint, sized memory regions and verifies SHA-256
 * before decoding, then again before a GDPC is cached or mounted. */
#define SHARED 16
#define REPEATS 128
#define MAX_WORK (48u*1024*1024)
#define MAX_OUTPUT (64u*1024*1024)
#define MAX_COLUMNS 64

static i64 magnitude(i64 a) { return a<0 ? -a : a; }
static i64 mirror(i64 a,i64 b,i64 d) {
    return (a<0 ? -1 : 1)*(d-magnitude(b));
}

/* Integer predictor for the common generated octahedral tangent. An exact
 * signed residue accounts for artist edits, handedness and all rounding. */
static void tangent(u32 r[4]) {
    i64 x=(i64)r[0]*2-65534, y=(i64)r[1]*2-65534;
    i64 z=65535-magnitude(x)-magnitude(y);
    if (z<0) {
        x+=x<0 ? -z : z;
        y+=y<0 ? -z : z;
    }
    i64 a=-x*z-y*y, b=y*x-z*z, c=z*y+x*x;
    i64 den=magnitude(a)+magnitude(b)+magnitude(c);
    if (!den) den=1;
    if (c<0) {
        i64 a0=a;
        a=mirror(a,b,den);
        b=mirror(b,a0,den);
    }
    r[2]=(u16)(r[2]+(den+a)*65535/(2*den));
    r[3]=(u16)(r[3]+((den+b)*65535+2*den*65535)/(4*den));
}

static u32 signed_delta(u32 x) { return (x>>1) ^ (0u-(x&1)); }

static u32 load_width(const u8 *p,u32 width) {
    if (width==4) return word(p);
    if (width==2) return p[0] | ((u32)p[1]<<8);
    return *p;
}

static u32 plane(const u8 *p,u32 rows,u32 width) {
    u32 a=*p;
    if (width>1) a|=(u32)p[rows]<<8;
    if (width==4) a|=((u32)p[2*rows]<<16) | ((u32)p[3*rows]<<24);
    return a;
}

static inline __attribute__((always_inline)) int expand_rows(u8 *dst, u32 n, const u8 *base,
                 const u8 *src,u32 len,u32 coding) {
    u32 op=coding&127, repeat=coding&REPEATS;
    u32 width=(coding>>8)&255, cols=coding>>16;
    if ((width!=1 && width!=2 && width!=4) || !cols || cols>MAX_COLUMNS || op==SHARED || op>17)
        return 0;
    if (op==1 || op==14 || op==15) cols=3;
    if (op==13 && cols!=1) return 0;
    if (op>=10 && op<=12 && (cols!=4 || width!=2)) return 0;
    if ((op==7 || op==8 || op==9 || op==12) && !base) return 0;
    u32 stride=cols*width;
    if (n%stride || !n) return 0;
    u32 count=n/stride, rows=count, back=0, repeats=0;
    const u8 *mask=NULL,*distances=NULL;
    if (repeat) {
        if (len<4 || count>65535) return 0;
        rows=word(src);
        if (!rows || rows>=count) return 0;
        repeats=count-rows;
        u32 bytes=(count+7)/8;
        u32 prefix=4+bytes+2*repeats;
        if (prefix>len) return 0;
        mask=src+4;
        distances=mask+bytes;
        src+=prefix;
        len-=prefix;
    }
    if (rows*stride>len) return 0;
    if (op==0 && !repeat) {
        memcpy(dst,src,n);
        return 1;
    }
    u32 last[MAX_COLUMNS]={0}, second[MAX_COLUMNS]={0}, third[MAX_COLUMNS]={0};
    u32 max_index=0,j=0,k=0;
    for (u32 i=0;i<count;++i) {
        u8 *out=dst+i*stride;
        if (mask && (mask[i>>3]&(1u<<(i&7)))) {
            if (k>=repeats) return 0;
            back=(u16)(back+signed_delta(plane(distances+k,repeats,2)));
            if (!back || back>i) return 0;
            memcpy(out,out-back*stride,stride);
            ++k;
            continue;
        }
        if (j>=rows) return 0;
        if (op==0) {
            memcpy(out,src+j*stride,stride);
            ++j;
            continue;
        }
        u32 r[MAX_COLUMNS];
        for (u32 c=0;c<cols;++c) {
            u32 v=plane(src+c*width*rows+j,rows,width);
            if (op==3 || (op==10 && c<2) || (op==17 && !c)) {
                /* Bit plane transpose only. */
            } else if (op==9) {
                v^=load_width(base+i*stride+c*width,width);
            } else {
                v=signed_delta(v);
                if (op==13) {
                    if (i) v+=max_index+1;
                    v=(u16)v;
                    if (v>max_index) max_index=v;
                } else if (op==14 || op==15) {
                    v+=c ? r[op==14 ? 0 : c-1] : last[0];
                    if (!c) last[0]=v;
                } else if (op>=10 && c>=2) {
                    /* Add tangent predictor once both normals are present. */
                } else {
                    if (op!=7 && op!=12) {
                        if (op==6) { v+=third[c]; third[c]=v; }
                        if (op==5 || op==6) { v+=second[c]; second[c]=v; }
                        v+=last[c];
                        last[c]=v;
                    }
                    if (op==7 || op==8 || op==12)
                        v+=load_width(base+i*stride+c*width,width);
                }
            }
            r[c]=width==2 ? (u16)v : v;
        }
        if (op>=10 && op<=12) tangent(r);
        for (u32 c=0;c<cols;++c)
            memcpy(out+c*width,r+c,width);
        ++j;
    }
    return j==rows && k==repeats;
}

/* The same checked row loop restores every field. Specialize only the
 * common layouts in the opening so the compiler folds predictor branches,
 * unrolls short vectors and emits constant-width WebAssembly stores. */
static int field(u8 *dst, u32 n, const u8 *base, const u8 *src, u32 len, u32 coding) {
#define COMMON_FIELD(op, width, cols) \
    case ((op) | ((width) << 8) | ((cols) << 16)): \
        return expand_rows(dst, n, base, src, len, (op) | ((width) << 8) | ((cols) << 16));
    switch (coding) {
    COMMON_FIELD(17, 4, 2)
    COMMON_FIELD(4 | REPEATS, 4, 3)
    COMMON_FIELD(13, 2, 1)
    COMMON_FIELD(4, 4, 3)
    COMMON_FIELD(4, 4, 6)
    COMMON_FIELD(4, 2, 4)
    COMMON_FIELD(4, 2, 8)
    COMMON_FIELD(11, 2, 4)
    COMMON_FIELD(4, 4, 2)
    COMMON_FIELD(4, 1, 3)
    COMMON_FIELD(11 | REPEATS, 2, 4)
    COMMON_FIELD(5, 4, 3)
    COMMON_FIELD(2, 2, 1)
    COMMON_FIELD(14, 2, 1)
    COMMON_FIELD(6, 4, 6)
    COMMON_FIELD(4 | REPEATS, 2, 4)
    COMMON_FIELD(5 | REPEATS, 4, 3)
    COMMON_FIELD(10, 2, 4)
    COMMON_FIELD(0 | REPEATS, 4, 3)
    COMMON_FIELD(3 | REPEATS, 4, 3)
    default:
        return expand_rows(dst, n, base, src, len, coding);
    }
#undef COMMON_FIELD
}

static int fits(u32 start,u32 size,u32 total) {
    return start<=total && size<=total-start;
}

/* Frame layout: record count, record header/commands, gap bytes, planes.
 * Each record writes either a literal interval or one native RSCC.
 * Reconstruction is sequential so no write can alias an earlier record. */
static u32 frame(u8 *dst,u32 cap,const u8 *data,u32 n,u8 *tmp,u32 avail,
                 const u8 *dict,u32 dict_size) {
    if (n<4) return 0;
    u32 count=word(data),head=4;
    for (u32 i=0;i<count;i++) {
        if (!fits(head,20,n)) return 0;
        u32 fields=word(data+head+12);
        head+=20;
        if (fields>(n-head)/20) return 0;
        head+=fields*20;
    }
    /* unpack() and native compression share one arena. Hold it only after
     * the frame has been decompressed, never across interval boundaries. */
    ZSTD_CCtx *ctx=NULL;
    u32 at=4,total=0;
    for (u32 i=0;i<count;i++) {
        u32 size=word(data+at), raw=word(data+at+4), level=word(data+at+8);
        u32 fields=word(data+at+12),gap=word(data+at+16);
        at+=20;
        if (!size || !raw || !fits(total,size,cap) || gap>n-head || level>4) return 0;
        gap+=head;
        if (level ? raw>avail : raw!=size) return 0;
        u8 *s=level ? tmp : dst+total;
        u32 pos=0;
        for (u32 j=0;j<fields;j++,at+=20) {
            u32 skip=word(data+at), bytes=word(data+at+4), offset=word(data+at+8);
            u32 base=word(data+at+12), coding=word(data+at+16);
            if (!fits(gap,skip,n) || !fits(pos,skip,raw)) return 0;
            memcpy(s+pos,data+gap,skip);
            gap+=skip;
            pos+=skip;
            if (!fits(pos,bytes,raw) || (base && !fits(base,bytes,pos))) return 0;
            if ((coding&255)==SHARED) {
                if (!dict || !fits(offset,bytes,dict_size)) return 0;
                memcpy(s+pos,dict+offset,bytes);
            } else {
                if (offset>n || !field(s+pos,bytes,base ? s+base : NULL,
                                        data+offset,n-offset,coding)) return 0;
            }
            pos+=bytes;
        }
        if (!fits(gap,raw-pos,n)) return 0;
        memcpy(s+pos,data+gap,raw-pos);
        if (level) {
            if (!ctx) ctx=ZSTD_initStaticCCtx(aligned_workspace,sizeof(aligned_workspace));
            if (!ctx || encode_native(ctx,dst+total,size,s,raw,level)!=size) return 0;
        }
        total+=size;
    }
    return total;
}

/* For one interval, the browser worker places out at input+24. Keep the
 * payload fully consumed by unpack() into disjoint work space before frame()
 * writes the first output byte. Multi-interval callers keep buffers separate. */
API u32 restore(u8 *out,u32 size,const u8 *input,u32 length,
                const u8 *dict,u32 dict_size,u8 *work,u32 work_size) {
    if (length<16 || word(input)!=0x315a4f41u || word(input+4)!=size ||
        !size || size>MAX_OUTPUT || word(input+8)!=work_size || work_size>MAX_WORK) return 0;
    u32 count=word(input+12),at=16,pos=0;
    for (u32 i=0;i<count;i++) {
        if (!fits(at,8,length)) return 0;
        u32 bytes=word(input+at), n=word(input+at+4);
        at+=8;
        if (!fits(at,bytes,length) || n>work_size || !unpack(work,n,input+at,bytes)) return 0;
        u32 done=frame(out+pos,size-pos,work,n,work+n,work_size-n,dict,dict_size);
        if (!done) return 0;
        pos+=done;
        at+=bytes;
    }
    return at==length && pos==size;
}
