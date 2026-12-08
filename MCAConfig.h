// MCAConfig.h - every game-build-dependent value used by the autoclicker, with provenance.
//
// Target build : Minecraft PE 1.1.5, same minecraftpe binary used throughout this project
//                (Mach-O arm64, UUID below). Both the Zhenya-client IPA and the plain 1.1.5 IPA
//                you sent carry this exact binary.
// Address kind : *RVA = link-time VA minus 0x100000000 (same convention as MMXConfig.h).
// Status tags  : VERIFIED = read from disassembly of this exact binary. ASSUMED = a default the
//                runtime lets you correct; never silently treated as VERIFIED.
#pragma once
#include <cstdint>

namespace mca::cfg {

// VERIFIED: LC_UUID of the supplied binary. The autoclicker refuses to install on any other build.
inline constexpr uint8_t kMainUUID[16] = {0xd0, 0x63, 0xa5, 0x3e, 0x8f, 0xf8, 0x36, 0x97,
                                          0x8b, 0xfa, 0xf4, 0x7f, 0xa8, 0xcc, 0x13, 0x95};
inline constexpr uint64_t kMainTextVmSize = 0x150c000;

// VERIFIED. This is the plain C function -[minecraftpeViewController touchesBegan:withEvent:] /
// touchesMoved: / touchesEnded: all call for every real touch, right after converting the touch's
// UIKit point to pixels: void touchDispatch(int action, int isBegin, int pixelX, int pixelY, long
// touchIndex). Observed call sites and their exact (action, isBegin) pairs:
//   touchesBegan:  (1, 1)   touchesMoved:  (0, 0)   touchesEnded:  (1, 0)
// Internally it clamps touchIndex to [0, 11] and writes into the engine's own 12-slot touch-state
// tables, so a bad index is harmless rather than corrupting memory. No "self" argument: it is a
// free function, not a method, so it works from any thread/context once the game has started.
inline constexpr uint64_t kTouchDispatchRVA = 0x6aeb58;
inline constexpr int kActionEdge = 1;   // "action" for a down or an up (an edge)
inline constexpr int kActionMove = 0;   // "action" for a move (not used here)
inline constexpr int kIsDown = 1;       // "isBegin" for touchesBegan (press)
inline constexpr int kIsUp = 0;         // "isBegin" for touchesEnded (release)

// VERIFIED. -[minecraftpeViewController _startTrackingTouch:] / _stopTrackingTouch: manage a
// 12-slot table keyed by the raw pointer identity of whatever is passed in; neither call sends any
// message to that pointer; it is only ever compared and stored, so a small heap-allocated "key"
// object of our own works exactly like a real UITouch would for this purpose. Resolved by selector
// name through the normal Objective-C runtime, so no address or ASLR slide is needed for these two.
inline constexpr const char* kClassName = "minecraftpeViewController";
inline constexpr const char* kStartTrackingSel = "_startTrackingTouch:";
inline constexpr const char* kStopTrackingSel = "_stopTrackingTouch:";

// ASSUMED. Where on screen a synthetic tap lands, as a fraction of the EAGLView's own bounds
// (0,0 = top-left, 1,1 = bottom-right). Screen centre is clear of the hotbar, the joystick and the
// pause button in the classic MCPE touch scheme, and the attack target is whatever the crosshair
// (always screen-centre) is looking at, not the tap's exact position — so this rarely needs to
// change. If taps land on a button instead of attacking, adjust this and rebuild, or expose it as
// a setting; the overlay's position is independent of this and only marks where to hold.
inline constexpr double kTapFracX = 0.5;
inline constexpr double kTapFracY = 0.46;

inline constexpr int kMinCPS = 1;
inline constexpr int kMaxCPS = 15;
inline constexpr double kDownUpGapSec = 1.0 / 30.0;  // > one frame at 60 Hz, so down and up land in separate engine ticks

}  // namespace mca::cfg
