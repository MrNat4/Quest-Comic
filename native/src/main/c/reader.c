// Per-call, read-only, memory-bounded libarchive bridge. No extraction path,
// persistent native pointer or callback into Godot survives a request.
#include <archive.h>
#include <archive_entry.h>
#include <limits.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define MAX_ITEMS 20000
#define MAX_NAME 4096
#define MIB (1024u * 1024u)
#define MAX_INDEX (8 * MIB)
#define MAX_PAGE (32 * MIB)
#define MAX_EXPANDED (2ULL * 1024ULL * MIB)

// Linker wrapping applies to code statically linked into this decoder only.
// Cap cumulative allocation per request, even for untrusted dictionaries and
// metadata allocated *before* archive_read_next_header returns to us.
static _Thread_local size_t left;
void *__real_malloc(size_t);
void *__real_calloc(size_t, size_t);
void *__real_realloc(void *, size_t);

void *__wrap_malloc(size_t n) {
    if (n > left) return NULL;
    left -= n;
    return __real_malloc(n);
}

void *__wrap_calloc(size_t n, size_t width) {
    if (width && n > left / width) return NULL;
    left -= n * width;
    return __real_calloc(n, width);
}

void *__wrap_realloc(void *p, size_t n) {
    if (n > left) return NULL;
    left -= n;
    return __real_realloc(p, n);
}

static void little32(unsigned char *out, uint32_t value) {
    for (int k = 0; k < 4; ++k) out[k] = (unsigned char)(value >> (8 * k));
}

// Emit [ordinal, decoded length, name length, UTF-8 name] for regular files.
// Keeping the physical ordinal disambiguates duplicate names and lets Godot
// apply the same natural sort and visibility rules as its CBZ implementation.
static int append_entry(unsigned char *dst, size_t *used, int ordinal,
                        int64_t size, struct archive_entry *entry) {
    const char *name = archive_entry_pathname_utf8(entry);
    if (!name) name = archive_entry_pathname(entry);
    if (!name) return 1;
    size_t len = strnlen(name, MAX_NAME + 1);
    if (!len || len > MAX_NAME || 12 + len > MAX_INDEX - *used) return 0;
    unsigned char *out = dst + *used;
    little32(out, (uint32_t)ordinal);
    little32(out + 4, size <= MAX_PAGE ? (uint32_t)size : 0);
    little32(out + 8, (uint32_t)len);
    memcpy(out + 12, name, len);
    *used += 12 + len;
    return 1;
}

static int read_member(struct archive *a, unsigned char *dst, size_t expected) {
    size_t used = 0;
    unsigned empty = 0;
    for (;;) {
        const void *block;
        size_t len;
        la_int64_t offset;
        int status = archive_read_data_block(a, &block, &len, &offset);
        if (status == ARCHIVE_EOF) return used == expected;
        if (status != ARCHIVE_OK) return 0;
        // The RAR5 reader may fill its window before emitting a block.
        if (!len && ++empty <= 128) continue;
        empty = 0;
        if (!block || !len || offset != (la_int64_t)used ||
                len > expected - used) return 0;
        memcpy(dst + used, block, len);
        used += len;
    }
}

// -1 requests a bounded index. Nonnegative ordinals request exactly one file.
// The caller owns the descriptor and the returned buffer (free after use).
static unsigned char *read_request(int fd, int target, int expected, size_t *length) {
    *length = 0;
    left = 144 * MIB;
    struct stat st;
    if (target < -1 || target >= MAX_ITEMS ||
        (target >= 0 && (expected < 1 || expected > (int)MAX_PAGE)) ||
        fstat(fd, &st) != 0 || st.st_size < 1 || st.st_size > UINT32_MAX ||
        lseek(fd, 0, SEEK_SET) != 0) return NULL;
    struct archive *a = archive_read_new();
    if (!a) return NULL;
    unsigned char *dst = NULL;
    size_t used = 0;
    uint64_t total = 0;
    if (archive_read_support_format_rar(a) != ARCHIVE_OK ||
        archive_read_support_format_rar5(a) != ARCHIVE_OK ||
        archive_read_support_format_7zip(a) != ARCHIVE_OK ||
        archive_read_support_format_tar(a) != ARCHIVE_OK ||
        archive_read_open_fd(a, fd, 64 * 1024) != ARCHIVE_OK) goto finish;
    dst = malloc(target < 0 ? MAX_INDEX : (size_t)expected);
    if (!dst) goto finish;
    for (int i = 0; i <= MAX_ITEMS; ++i) {
        struct archive_entry *entry;
        int status = archive_read_next_header(a, &entry);
        if (status == ARCHIVE_EOF) {
            if (target < 0) *length = used;
            break;
        }
        if ((status != ARCHIVE_OK && status != ARCHIVE_WARN) || i >= MAX_ITEMS ||
            !entry || archive_entry_is_encrypted(entry)) break;
        int64_t size = archive_entry_size(entry);
        if (size < 0 || (uint64_t)size > MAX_EXPANDED - total) break;
        total += (uint64_t)size;
        int regular = archive_entry_filetype(entry) == AE_IFREG &&
                !archive_entry_symlink(entry) && !archive_entry_hardlink(entry) &&
                !archive_entry_sparse_count(entry);
        if (i == target) {
            if (regular && expected == size && read_member(a, dst, expected))
                *length = (size_t)expected;
            break;
        }
        if (regular && target < 0 && !append_entry(dst, &used, i, size, entry)) break;
        if (archive_read_data_skip(a) != ARCHIVE_OK) break;
    }
finish:
    archive_read_free(a);
    if (!*length) { free(dst); return NULL; }
    return dst;
}

#ifdef __ANDROID__
#include <jni.h>
JNIEXPORT jbyteArray JNICALL
Java_com_mrnat_questcomic_importer_QuestComic_unpack(
        JNIEnv *env, jclass clazz, jint fd, jint target, jint expected) {
    (void)clazz;
    size_t len;
    unsigned char *data = read_request(fd, target, expected, &len);
    jbyteArray out = (*env)->NewByteArray(env, (jsize)len);
    if (out && data) (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (jbyte *)data);
    free(data);
    return out;
}
#else
#include <fcntl.h>
#include <stdio.h>
// Host-only regression probe. Writes solely to stdout.
int main(int argc, char **argv) {
    if (argc != 4) return 2;
    int fd = open(argv[1], O_RDONLY);
    if (fd < 0) return 2;
    size_t len;
    unsigned char *data = read_request(fd, atoi(argv[2]), atoi(argv[3]), &len);
    close(fd);
    if (!data) return 1;
    int ok = fwrite(data, 1, len, stdout) == len;
    free(data);
    return ok ? 0 : 1;
}
#endif
