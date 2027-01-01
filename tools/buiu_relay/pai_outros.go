//go:build !windows

package main

import "syscall"

func isParentAlive(pid int) bool {
	if pid <= 0 {
		return true
	}
	return syscall.Kill(pid, 0) == nil
}
