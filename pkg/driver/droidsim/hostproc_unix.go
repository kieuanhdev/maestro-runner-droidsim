//go:build !windows

package droidsim

import (
	"errors"
	"syscall"
)

// defaultHostProcessAlive reports whether host process pid exists.
func defaultHostProcessAlive(pid int) bool {
	if pid <= 0 {
		return false
	}
	err := syscall.Kill(pid, 0)
	return err == nil || errors.Is(err, syscall.EPERM)
}

// defaultHostProcessKill sends SIGKILL to host process pid. A process that is
// already gone is success.
func defaultHostProcessKill(pid int) error {
	if pid <= 0 {
		return nil
	}
	if err := syscall.Kill(pid, syscall.SIGKILL); err != nil && !errors.Is(err, syscall.ESRCH) {
		return err
	}
	return nil
}
