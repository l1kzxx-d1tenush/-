// MCAUserDefaults.h - the only two settings this project persists, kept in one place.
#pragma once

namespace mca_defaults {
int GetEnabled(void);
int GetCPS(void);
void SetEnabled(int on);
void SetCPS(int cps);
}  // namespace mca_defaults
