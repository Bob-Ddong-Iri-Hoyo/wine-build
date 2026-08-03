# wine-crossover-26.1.0

The patch wraps `NtQueryDirectoryObject` on x86_64 clang builds so BOOLEAN
arguments 4 and 5 are zero-extended before entering CrossOver's Unix-side
syscall implementation. This was the fix that stopped the CrossOver 64-bit
object-directory enumeration rewind seen during Steam initialization.

## What's New

- Added native process lifecycle reporting for more reliable installer,
  launcher, updater, Steam game, and regular application state tracking in
  BDIH Launcher.
- Improved Steam startup stability with the BDIH Steam CEF launch-argument
  baseline and an additional DWARF error-reporting crash guard.

## Availability

- **Verified On**
  - Eternal Return
