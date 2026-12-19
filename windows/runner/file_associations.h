#ifndef RUNNER_FILE_ASSOCIATIONS_H_
#define RUNNER_FILE_ASSOCIATIONS_H_

// Registers per-user file associations for DB Lens when running a release build.
// Skips the registry write when the current executable path is already recorded
// as registered. Best-effort: registry failures never block app startup.
void RegisterFileAssociationsIfNeeded();

#endif  // RUNNER_FILE_ASSOCIATIONS_H_
