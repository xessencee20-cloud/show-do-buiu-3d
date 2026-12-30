//go:build !windows

package main

import (
	"os/exec"
	"syscall"
)

func hideConsoleWindow(_ *exec.Cmd) {}

func isParentAlive(pid int) bool {
	if pid <= 0 {
		return true
	}
	return syscall.Kill(pid, 0) == nil
}
