#!/usr/bin/env python3
"""Souqna load-test skeleton (1000 fake users).

DRY RUN by default: prints the plan, sends nothing.
Running against production requires BOTH --run and the env var
SOUQNA_LOADTEST_APPROVED=1 (Anwar's explicit approval) plus a
Firebase Auth/Firestore REST setup with test accounts only.
Never point this at real users' data.
"""
import os, sys

USERS = 1000
ACTIONS = ["signup", "login", "list_listings_page1", "open_listing",
           "favorite", "send_message", "publish_listing"]

def main() -> int:
    if "--run" not in sys.argv or os.environ.get("SOUQNA_LOADTEST_APPROVED") != "1":
        print(f"DRY RUN: would simulate {USERS} fake users x {ACTIONS}")
        print("Refusing to run: need --run and SOUQNA_LOADTEST_APPROVED=1")
        return 0
    print("Approved run not implemented in skeleton; use k6/Firebase emulator first.")
    return 1

if __name__ == "__main__":
    raise SystemExit(main())
