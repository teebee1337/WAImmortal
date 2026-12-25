#import "JailedHook.h"
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <mach/mach.h>
#include <mach/vm_map.h>
#include <mach/vm_page_size.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <os/lock.h>
#include <stdatomic.h>
#if __has_feature(ptrauth_calls)
#include <ptrauth.h>
#endif

#ifdef WAIMMORTAL_JAILED
void MSHookMessageEx(Class _class, SEL message, IMP hook, IMP *old) {
    if (!_class || !message || !hook) {
        if (old) *old = NULL;
        return;
    }
    Method method = class_getInstanceMethod(_class, message);
    if (!method) {
        if (old) *old = NULL;
        return;
    }
    IMP origImp = method_getImplementation(method);
    const char *typeEncoding = method_getTypeEncoding(method);
    if (old) {
        *old = origImp;
        atomic_thread_fence(memory_order_release);
    }
    if (!class_addMethod(_class, message, hook, typeEncoding)) {
        IMP prev = method_setImplementation(method, hook);
        if (old && prev != origImp) {
            *old = prev;
            atomic_thread_fence(memory_order_release);
        }
    }
}
#endif

struct rebindings_entry {
    struct waimmortal_rebinding *rebindings;
    size_t rebindings_nel;
    struct rebindings_entry *next;
};

static struct rebindings_entry *_rebindings_head = NULL;
static os_unfair_lock _rebindings_lock = OS_UNFAIR_LOCK_INIT;
static os_unfair_lock _rebind_patch_lock = OS_UNFAIR_LOCK_INIT;

static int prepend_rebindings(struct rebindings_entry **rebindings_head,
                              struct waimmortal_rebinding rebindings[],
                              size_t nel) {
    struct rebindings_entry *new_entry = (struct rebindings_entry *)malloc(sizeof(struct rebindings_entry));
    if (!new_entry) return -1;
    new_entry->rebindings = (struct waimmortal_rebinding *)malloc(sizeof(struct waimmortal_rebinding) * nel);
    if (!new_entry->rebindings) {
        free(new_entry);
        return -1;
    }
    memcpy(new_entry->rebindings, rebindings, sizeof(struct waimmortal_rebinding) * nel);
    new_entry->rebindings_nel = nel;
    new_entry->next = *rebindings_head;
    *rebindings_head = new_entry;
    return 0;
}

static void perform_rebinding_with_section(struct rebindings_entry *rebindings,
                                           const struct section_64 *section,
                                           intptr_t slide,
                                           const struct nlist_64 *symtab,
                                           uint32_t nsyms,
                                           const char *strtab,
                                           uint32_t strsize,
                                           const uint32_t *indirect_symtab,
                                           uint32_t nindirectsyms,
                                           int is_data_const,
                                           int is_auth_got) {
    (void)is_auth_got;
    if (section->reserved1 >= nindirectsyms) return;
    uint32_t *indirect_symbol_indices = (uint32_t *)(indirect_symtab + section->reserved1);
    void **indirect_symbol_bindings = (void **)((uintptr_t)slide + section->addr);

    size_t count = section->size / sizeof(void *);
    size_t max_count = (size_t)(nindirectsyms - section->reserved1);
    if (count > max_count) count = max_count;
    vm_address_t last_rw_page = 0;
    for (size_t i = 0; i < count; i++) {
        uint32_t symtab_index = indirect_symbol_indices[i];
        if (symtab_index == INDIRECT_SYMBOL_ABS ||
            symtab_index == INDIRECT_SYMBOL_LOCAL ||
            symtab_index == (INDIRECT_SYMBOL_LOCAL | INDIRECT_SYMBOL_ABS)) {
            continue;
        }
        if (symtab_index >= nsyms) {
            continue;
        }
        uint32_t strtab_offset = symtab[symtab_index].n_un.n_strx;
        if (strtab_offset >= strsize || (strsize - strtab_offset) < 2) {
            continue;
        }
        const char *symbol_name = strtab + strtab_offset;
        size_t max_name_len = (size_t)(strsize - strtab_offset);
        if (symbol_name[0] != '_' || symbol_name[1] == '\0' ||
            memchr(&symbol_name[1], '\0', max_name_len - 1) == NULL) {
            continue;
        }

        struct rebindings_entry *cur = rebindings;
        while (cur) {
            for (size_t j = 0; j < cur->rebindings_nel; j++) {
                if (strcmp(&symbol_name[1], cur->rebindings[j].name) == 0) {
                    void *orig_val = indirect_symbol_bindings[i];
#if __has_feature(ptrauth_calls)
                    if (is_auth_got && orig_val != NULL) {
                        orig_val = ptrauth_auth_and_resign(orig_val, ptrauth_key_asia, &indirect_symbol_bindings[i],
                                                           ptrauth_key_function_pointer, 0);
                    }
#endif
                    if (cur->rebindings[j].replaced != NULL &&
                        atomic_load_explicit((_Atomic(void *) *)cur->rebindings[j].replaced, memory_order_relaxed) == NULL &&
                        orig_val != cur->rebindings[j].replacement) {
                        atomic_store_explicit((_Atomic(void *) *)cur->rebindings[j].replaced, orig_val, memory_order_release);
                    }
                    vm_address_t page = trunc_page((vm_address_t)&indirect_symbol_bindings[i]);
                    if (page != last_rw_page) {
                        if (is_data_const && last_rw_page != 0) {
                            vm_protect(mach_task_self(), last_rw_page, vm_page_size, FALSE, VM_PROT_READ);
                        }
                        kern_return_t kr = vm_protect(mach_task_self(), page, vm_page_size, FALSE,
                                                      VM_PROT_READ | VM_PROT_WRITE);
                        if (kr != KERN_SUCCESS) {
                            kr = vm_protect(mach_task_self(), page, vm_page_size, FALSE,
                                            VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
                        }
                        if (kr != KERN_SUCCESS) {
                            last_rw_page = 0;
                            goto symbol_loop;
                        }
                        last_rw_page = page;
                    }
                    void *new_val = cur->rebindings[j].replacement;
#if __has_feature(ptrauth_calls)
                    if (is_auth_got && new_val != NULL) {
                        new_val = ptrauth_auth_and_resign(new_val, ptrauth_key_function_pointer, 0,
                                                          ptrauth_key_asia, &indirect_symbol_bindings[i]);
                    }
#endif
                    atomic_store_explicit((_Atomic(void *) *)&indirect_symbol_bindings[i], new_val, memory_order_release);
                    goto symbol_loop;
                }
            }
            cur = cur->next;
        }
    symbol_loop:;
    }
    if (is_data_const && last_rw_page != 0) {
        vm_protect(mach_task_self(), last_rw_page, vm_page_size, FALSE, VM_PROT_READ);
    }
}

static void rebind_symbols_for_image(struct rebindings_entry *rebindings,
                                     const struct mach_header *header,
                                     intptr_t slide) {
    Dl_info selfInfo;
    if (dladdr((const void *)&_rebindings_head, &selfInfo) != 0 &&
        header == (const struct mach_header *)selfInfo.dli_fbase) {
        return;
    }
    Dl_info info;
    if (dladdr(header, &info) == 0 || !info.dli_fname || strstr(info.dli_fname, ".app/") == NULL) {
        return;
    }

    if (header->magic != MH_MAGIC_64) {
        return;
    }

    const struct segment_command_64 *cur_seg_cmd;
    const struct segment_command_64 *linkedit_segment = NULL;
    const struct symtab_command *symtab_cmd = NULL;
    const struct dysymtab_command *dysymtab_cmd = NULL;

    uintptr_t cmds_start = (uintptr_t)header + sizeof(struct mach_header_64);
    uintptr_t cmds_end = cmds_start + header->sizeofcmds;
    if (cmds_end < cmds_start) {
        return;
    }

    uintptr_t cur = cmds_start;
    for (uint32_t i = 0; i < header->ncmds; i++) {
        if (cur + sizeof(struct load_command) > cmds_end) {
            return;
        }
        cur_seg_cmd = (const struct segment_command_64 *)cur;
        if (cur_seg_cmd->cmdsize < sizeof(struct load_command) || cur_seg_cmd->cmdsize > cmds_end - cur) {
            return;
        }
        if (cur_seg_cmd->cmd == LC_SEGMENT_64 && cur_seg_cmd->cmdsize >= sizeof(struct segment_command_64)) {
            if (strcmp(cur_seg_cmd->segname, SEG_LINKEDIT) == 0) {
                linkedit_segment = cur_seg_cmd;
            }
        } else if (cur_seg_cmd->cmd == LC_SYMTAB && cur_seg_cmd->cmdsize >= sizeof(struct symtab_command)) {
            symtab_cmd = (const struct symtab_command *)cur_seg_cmd;
        } else if (cur_seg_cmd->cmd == LC_DYSYMTAB && cur_seg_cmd->cmdsize >= sizeof(struct dysymtab_command)) {
            dysymtab_cmd = (const struct dysymtab_command *)cur_seg_cmd;
        }
        cur += cur_seg_cmd->cmdsize;
    }

    if (!symtab_cmd || !dysymtab_cmd || !linkedit_segment || !dysymtab_cmd->nindirectsyms) {
        return;
    }
    uint64_t linkedit_end = linkedit_segment->fileoff + linkedit_segment->filesize;
    if (linkedit_end < linkedit_segment->fileoff ||
        symtab_cmd->symoff < linkedit_segment->fileoff ||
        symtab_cmd->stroff < linkedit_segment->fileoff ||
        dysymtab_cmd->indirectsymoff < linkedit_segment->fileoff ||
        (uint64_t)symtab_cmd->symoff + (uint64_t)symtab_cmd->nsyms * sizeof(struct nlist_64) > linkedit_end ||
        (uint64_t)symtab_cmd->stroff + (uint64_t)symtab_cmd->strsize > linkedit_end ||
        (uint64_t)dysymtab_cmd->indirectsymoff + (uint64_t)dysymtab_cmd->nindirectsyms * sizeof(uint32_t) > linkedit_end) {
        return;
    }

    uintptr_t linkedit_base = (uintptr_t)slide + linkedit_segment->vmaddr - linkedit_segment->fileoff;
    const struct nlist_64 *symtab = (const struct nlist_64 *)(linkedit_base + symtab_cmd->symoff);
    const char *strtab = (const char *)(linkedit_base + symtab_cmd->stroff);
    const uint32_t *indirect_symtab = (const uint32_t *)(linkedit_base + dysymtab_cmd->indirectsymoff);

    cur = cmds_start;
    for (uint32_t i = 0; i < header->ncmds; i++, cur += cur_seg_cmd->cmdsize) {
        cur_seg_cmd = (const struct segment_command_64 *)cur;
        if (cur_seg_cmd->cmd == LC_SEGMENT_64 && cur_seg_cmd->cmdsize >= sizeof(struct segment_command_64)) {
            int is_data_const = (strcmp(cur_seg_cmd->segname, "__DATA_CONST") == 0 ||
                                 strcmp(cur_seg_cmd->segname, "__AUTH_CONST") == 0);
            if (strcmp(cur_seg_cmd->segname, SEG_DATA) != 0 && !is_data_const) {
                continue;
            }
            size_t sects_space = cur_seg_cmd->cmdsize - sizeof(struct segment_command_64);
            if ((size_t)cur_seg_cmd->nsects > sects_space / sizeof(struct section_64)) {
                continue;
            }
            for (uint32_t j = 0; j < cur_seg_cmd->nsects; j++) {
                const struct section_64 *sect =
                    (const struct section_64 *)(cur + sizeof(struct segment_command_64)) + j;
                uint32_t type = sect->flags & SECTION_TYPE;
                if (type == S_LAZY_SYMBOL_POINTERS || type == S_NON_LAZY_SYMBOL_POINTERS) {
                    int is_auth_got = (strncmp(sect->sectname, "__auth_got", sizeof(sect->sectname)) == 0);
                    perform_rebinding_with_section(rebindings, sect, slide, symtab, symtab_cmd->nsyms,
                                                   strtab, symtab_cmd->strsize,
                                                   indirect_symtab, dysymtab_cmd->nindirectsyms,
                                                   is_data_const, is_auth_got);
                }
            }
        }
    }
}

static void _rebind_symbols_for_image(const struct mach_header *header, intptr_t slide) {
    os_unfair_lock_lock(&_rebindings_lock);
    struct rebindings_entry *head = _rebindings_head;
    os_unfair_lock_unlock(&_rebindings_lock);
    if (head) {
        os_unfair_lock_lock(&_rebind_patch_lock);
        rebind_symbols_for_image(head, header, slide);
        os_unfair_lock_unlock(&_rebind_patch_lock);
    }
}

int waimmortal_rebind_symbols(struct waimmortal_rebinding rebindings[], size_t rebindings_nel) {
    os_unfair_lock_lock(&_rebindings_lock);
    int retval = prepend_rebindings(&_rebindings_head, rebindings, rebindings_nel);
    int is_first = (retval == 0 && _rebindings_head && !_rebindings_head->next);
    os_unfair_lock_unlock(&_rebindings_lock);
    if (retval < 0) return retval;

    if (is_first) {
        _dyld_register_func_for_add_image(_rebind_symbols_for_image);
    } else {
        uint32_t c = _dyld_image_count();
        for (uint32_t i = 0; i < c; i++) {
            _rebind_symbols_for_image(_dyld_get_image_header(i), _dyld_get_image_vmaddr_slide(i));
        }
    }
    return retval;
}
