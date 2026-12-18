# Build and design rules

- Use the pinned Nix flake for builds and tests. Do not rely on an ambient Odin compiler.
- Keep `src/vm.odin` allocation-free and free of OS, file, thread, and JIT dependencies.
- The device VM consumes validated images; malformed or unsupported programs return a status and must not panic.
- Do not turn the device runtime into a general Shen, Forth, or Joy reader/compiler. Host tools own parsing and lowering.
- Keep the 32-bit instruction and value encodings stable once an image-format version is released.

<!-- fg-stash:start -->
## Local storage with fg-stash

Use `fg-stash list` and `fg-stash plan` to check storage policies before cleanup. Respect pins. Use `fg-stash up DIR` for a local snapshot and `fg-stash history` to find its ID. Restore into a new directory with `fg-stash down ID DEST`.

For approved S3 data, add `--s3` to `up` or `down`. Use `fg-stash refresh` to update the private S3 index, `fg-stash index` to query it offline and `fg-stash archives` to find offloaded folders. An index entry alone does not verify a backup.

Use `fg-stash pin PATH` to keep a path local and `fg-stash add DIR --s3` for nightly backups. Only schedule removal when requested. `fg-stash cold DIR 30d` authorizes verified offload and local removal of the entire folder after 30 idle days. Cancel with `fg-stash uncold DIR`. The nightly job and `fg-stash run` both apply eligible removals.
<!-- fg-stash:end -->
