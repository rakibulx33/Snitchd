# Change something in a member's part

Input: a member's name or position first, then what to change ("Alif: set the swap limit to 60").

1. Resolve the member as in `workflows/member.md` step 1. If he is not the active member, run `workflows/member.md`
   for him first (including the SSH check).
2. Read the member's current files and recent commits on his branch.
3. If the change touches another member's file, or changes a contract: do not do it. Say who owns it and what to
   ask. Stop.
4. Write a short plan for the change: what changes, which files, which tests change, how you will check it.
   End with "Approve? yes / change something". Wait.
5. After "yes": make the change in small steps, run the module test and `make test`, commit, then follow
   `workflows/ship.md`.
6. Explain the change in easy English so the member can explain it in the viva.
