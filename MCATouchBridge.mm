// MCATouchBridge.mm - build-identity check + the native touch calls, isolated from the rest of the
// project so nothing else here needs to know an address.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <cstring>
#include "MCAConfig.h"
#include "MCATouchBridge.h"

namespace {

using TouchDispatchFn = void (*)(int action, int isBegin, int x, int y, long index);

uintptr_t g_mainBase = 0;
TouchDispatchFn g_dispatch = nullptr;
bool g_checked = false;
bool g_ok = false;

bool FindMainImage(uintptr_t& base, uint64_t& textVmSize) {
    const uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; ++i) {
        const mach_header* h = _dyld_get_image_header(i);
        if (!h || h->magic != MH_MAGIC_64 || h->filetype != MH_EXECUTE) continue;
        const auto* h64 = reinterpret_cast<const mach_header_64*>(h);
        if (h64->cputype != CPU_TYPE_ARM64) return false;
        const uint8_t* p = reinterpret_cast<const uint8_t*>(h64 + 1);
        const uint8_t* end = p + h64->sizeofcmds;
        bool uuidOk = false, haveText = false;
        uint64_t tv = 0;
        for (uint32_t c = 0; c < h64->ncmds; ++c) {
            if (p + sizeof(load_command) > end) break;
            const auto* lc = reinterpret_cast<const load_command*>(p);
            if (lc->cmdsize < sizeof(load_command) || p + lc->cmdsize > end) break;
            if (lc->cmd == LC_UUID && lc->cmdsize >= sizeof(uuid_command)) {
                const auto* u = reinterpret_cast<const uuid_command*>(p);
                uuidOk = std::memcmp(u->uuid, mca::cfg::kMainUUID, 16) == 0;
            } else if (lc->cmd == LC_SEGMENT_64 && lc->cmdsize >= sizeof(segment_command_64)) {
                const auto* s = reinterpret_cast<const segment_command_64*>(p);
                if (std::strncmp(s->segname, "__TEXT", 16) == 0) { tv = s->vmsize; haveText = true; }
            }
            p += lc->cmdsize;
        }
        if (!uuidOk || !haveText) return false;
        base = reinterpret_cast<uintptr_t>(h64);
        textVmSize = tv;
        return true;
    }
    return false;
}

// Finds the live minecraftpeViewController wherever it sits in the window/view-controller tree.
id FindGameViewController(void) {
    Class target = NSClassFromString(@(mca::cfg::kClassName));
    if (!target) return nil;
    NSMutableArray<UIViewController *> *stack = [NSMutableArray array];
    for (UIWindow *w in UIApplication.sharedApplication.windows)
        if (w.rootViewController) [stack addObject:w.rootViewController];
    while (stack.count) {
        UIViewController *vc = stack.lastObject;
        [stack removeLastObject];
        if ([vc isKindOfClass:target]) return vc;
        if (vc.presentedViewController) [stack addObject:vc.presentedViewController];
        for (UIViewController *child in vc.childViewControllers) [stack addObject:child];
    }
    return nil;
}

}  // namespace

int MCATouchAvailable(void) {
    if (g_checked) return g_ok;
    g_checked = true;
    uint64_t textVmSize = 0;
    if (!FindMainImage(g_mainBase, textVmSize)) return g_ok = false;
    if (textVmSize != mca::cfg::kMainTextVmSize) return g_ok = false;
    g_dispatch = reinterpret_cast<TouchDispatchFn>(g_mainBase + mca::cfg::kTouchDispatchRVA);
    return g_ok = true;
}

void* MCATouchBeginHold(void) {
    if (!MCATouchAvailable()) return nullptr;
    id vc = FindGameViewController();
    if (!vc) return nullptr;
    // Any unique, non-null pointer works as the table key; a tiny heap block we own is as good as
    // a real UITouch for this purpose, since neither tracking method sends it any message.
    void* key = ::operator new(1);
    SEL sel = sel_registerName(mca::cfg::kStartTrackingSel);
    using Fn = long (*)(id, SEL, void*);
    long idx = reinterpret_cast<Fn>(objc_msgSend)(vc, sel, key);
    if (idx < 0) {
        ::operator delete(key);
        return nullptr;
    }
    // Pack the slot index into the low byte of the handle's own address space isn't safe to assume,
    // so store it alongside: allocate a 2-word block instead and keep [0]=key marker, [1]=index.
    auto* box = new void*[2];
    box[0] = key;
    box[1] = reinterpret_cast<void*>(idx);
    return box;
}

void MCATouchSendEdge(void* handle, int press) {
    if (!handle || !g_ok) return;
    auto* box = static_cast<void**>(handle);
    const long idx = reinterpret_cast<long>(box[1]);
    id vc = FindGameViewController();
    UIView* view = [vc respondsToSelector:@selector(view)] ? ((id (*)(id, SEL))objc_msgSend)(vc, @selector(view)) : nil;
    if (!view) return;
    const CGRect b = view.bounds;
    float scale = 1.f;
    Ivar iv = class_getInstanceVariable([vc class], "viewScale");
    if (iv) scale = *reinterpret_cast<float*>(reinterpret_cast<uint8_t*>((__bridge void*)vc) + ivar_getOffset(iv));
    if (scale <= 0.f) scale = static_cast<float>(UIScreen.mainScreen.scale);
    const int px = static_cast<int>(b.size.width * mca::cfg::kTapFracX * scale);
    const int py = static_cast<int>(b.size.height * mca::cfg::kTapFracY * scale);
    const int isBegin = press ? mca::cfg::kIsDown : mca::cfg::kIsUp;
    g_dispatch(mca::cfg::kActionEdge, isBegin, px, py, idx);
}

void MCATouchEndHold(void* handle) {
    if (!handle) return;
    auto* box = static_cast<void**>(handle);
    id vc = FindGameViewController();
    if (vc) {
        SEL sel = sel_registerName(mca::cfg::kStopTrackingSel);
        using Fn = long (*)(id, SEL, void*);
        reinterpret_cast<Fn>(objc_msgSend)(vc, sel, box[0]);
    }
    ::operator delete(box[0]);
    delete[] box;
}
