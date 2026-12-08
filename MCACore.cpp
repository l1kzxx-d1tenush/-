#include "MCACore.h"
#include "MCAConfig.h"

namespace mca {

int ClampCPS(int cps) {
    if (cps < cfg::kMinCPS) return cfg::kMinCPS;
    if (cps > cfg::kMaxCPS) return cfg::kMaxCPS;
    return cps;
}

double IntervalForCPS(int cps) { return 1.0 / static_cast<double>(ClampCPS(cps)); }

void ClickEngine::SetEnabled(bool on) {
    enabled_ = on;
    if (!on) phase_ = Phase::Idle;
}

void ClickEngine::SetCPS(int cps) { cps_ = ClampCPS(cps); }

void ClickEngine::SetHeld(bool held) {
    held_ = held;
    if (!held) phase_ = Phase::Idle;
}

Action ClickEngine::Tick(double now) {
    if (!active()) {
        phase_ = Phase::Idle;
        return Action::None;
    }
    switch (phase_) {
        case Phase::Idle:
            phase_ = Phase::WaitUp;
            nextAt_ = now + cfg::kDownUpGapSec;
            return Action::Down;
        case Phase::WaitUp:
            if (now < nextAt_) return Action::None;
            phase_ = Phase::WaitDown;
            nextAt_ = now + IntervalForCPS(cps_) - cfg::kDownUpGapSec;
            if (nextAt_ < now) nextAt_ = now;  // very high CPS: fire the next down immediately, never go backwards
            return Action::Up;
        case Phase::WaitDown:
            if (now < nextAt_) return Action::None;
            phase_ = Phase::WaitUp;
            nextAt_ = now + cfg::kDownUpGapSec;
            return Action::Down;
    }
    return Action::None;  // unreachable, keeps older compilers quiet
}

}  // namespace mca
