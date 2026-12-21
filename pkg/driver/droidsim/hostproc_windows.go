//go:build windows

package droidsim

// droidsim (apksim) does not run on Windows hosts, so there is never a host
// apksim_engine process to track or kill.

func defaultHostProcessAlive(int) bool { return false }

func defaultHostProcessKill(int) error { return nil }
