// MCACore.h - the testable part of the autoclicker: CPS -> timing math and the hold/click state
// machine. No UIKit, no Objective-C, no game addresses here, so it runs and is tested on any host.
#pragma once
#include <cstdint>

namespace mca {

int ClampCPS(int cps);                 // clamps to [kMinCPS, kMaxCPS]
double IntervalForCPS(int cps);        // seconds between the start of consecutive clicks

// One click is DOWN then, one tick later, UP, repeated at the configured rate for as long as the
// hold button is held and the feature is enabled. Pure state machine: Tick() is told "now" and
// returns what to do; it performs no I/O itself, so it is fully testable without the game.
enum class Action { None, Down, Up };

class ClickEngine {
public:
    void SetEnabled(bool on);          // the menu toggle
    void SetCPS(int cps);              // the menu slider, clamped to [1, 15]
    void SetHeld(bool held);           // the overlay button's touch-down / touch-up
    bool enabled() const { return enabled_; }
    int cps() const { return cps_; }
    bool held() const { return held_; }
    bool active() const { return enabled_ && held_; }

    // Call once per display frame with the current monotonic time (seconds). Returns the action to
    // perform now, if any; the caller is responsible for actually sending it and must not call this
    // again until it has (each call advances the state machine by exactly one action).
    Action Tick(double now);

private:
    bool enabled_ = false;
    bool held_ = false;
    int cps_ = 8;  // a reasonable default inside the valid range; replaced by the saved setting at load
    enum class Phase { Idle, WaitDown, WaitUp } phase_ = Phase::Idle;
    double nextAt_ = 0.0;
};

}  // namespace mca
