# Fork patches

This fork (tomsozolins/vpnconnect) follows upstream `main` (walcew/vpnconnect) and adds the patches below.
Each patch is one PR in this fork. Its PR description gives the purpose and the tests.
The root `CLAUDE.md` and `AGENTS.md` are upstream files. Put fork notes here.

## Rules

- Open PRs only in tomsozolins/vpnconnect, never in walcew/vpnconnect.
  `gh pr create` in a fork targets the parent repo by default, so always pass
  `--repo tomsozolins/vpnconnect --base main`.
- The `upstream` remote is walcew/vpnconnect. Upstream sync: on a branch, merge upstream `main` into fork `main`,
  open a PR, and merge it with a merge commit, not a squash. A squash drops the upstream commits from the
  history, so the next sync conflicts.
- A new patch: open its PR and add its row here in the same PR.
- Stacked PRs: merge only the PR that targets `main`. Then rebase the next PR onto `main`
  and retarget it to `main` before it merges, or its patch never reaches `main`.
- TODO: After each upstream release or sync, examine each row. If upstream has the same logic,
  open a PR that reverts the patch and removes its row.

## Build and test

The fork has no GitHub Actions. Do the build and tests locally.
On an upstream sync, delete again any workflow that upstream adds or changes.

- Before you push a PR, in the direnv dev shell:
  `cd src-tauri && cargo build --release -p vpnconnect-helper && cargo test --workspace`,
  then `nix build` and `nix flake check`.
- After a PR merges to `main`, build VPN Connect with Nix and push it to the `tomsozolins` Cachix cache:

```sh
nix build github:tomsozolins/vpnconnect/<commit> --print-out-paths | cachix push tomsozolins
```

Build by the exact commit, so that the store path is the same as the one home-manager evaluates.

- When a change touches `package-lock.json`, update the `fetchNpmDeps` hash in `flake.nix`.
- When a change touches `src-tauri/Cargo.lock`, update `cargoHash` in `flake.nix`.
- To get a new hash, set it to `lib.fakeHash`, run `nix build`, and copy the `got:` value.

## Patches

| PR | Patch | Upstream | Drop it when |
|---|---|---|---|
| https://github.com/tomsozolins/vpnconnect/pull/1 | Nix flake, `.envrc`, `.gitignore` entries, this file | - | never (fork setup) |
| https://github.com/tomsozolins/vpnconnect/pull/1 | GitHub Actions workflows removed: the fork builds and tests only locally | - | never (fork setup) |
| https://github.com/tomsozolins/vpnconnect/pull/2 | Tauri update (tauri 2.13.1, tauri-build 2.8.1, plugins, npm `@tauri-apps/*` 2.13) and the tray move to `icon_templated`; tauri-build 2.5.6 copies resources into `target/<profile>/build/` with the Cargo 1.100 build layout | - | upstream has these or newer Tauri versions: take the upstream `Cargo.toml`, `Cargo.lock`, `package.json`, `package-lock.json` and `tray.rs`, then update the hashes in `flake.nix` |
| https://github.com/tomsozolins/vpnconnect/pull/7 | Unit tests of the Tauri crate use a temporary Profile store, so `cargo test --workspace` passes in the dev shell inside a sandbox; upstream opens the real config folder | - | the upstream tests in `vpn_manager.rs` and `gui_events.rs` no longer call `VpnManager::new()` |
