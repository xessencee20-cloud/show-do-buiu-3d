//go:build !windows

package main

import "fmt"

func askYesNo(title, message string) bool {
	fmt.Printf("[PROMPT] %s: %s -> auto-yes\n", title, message)
	return true
}

func showInfo(title, message string) {
	fmt.Printf("[INFO] %s: %s\n", title, message)
}

func showError(title, message string) {
	fmt.Printf("[ERR] %s: %s\n", title, message)
}
