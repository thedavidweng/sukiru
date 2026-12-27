# Changelog

## [1.25.1](https://github.com/thedavidweng/sukiru/compare/v1.25.0...v1.25.1) (2026-12-27)


### 📝 Documentation

* **agents:** trim always-loaded context and cap its size ([#160](https://github.com/thedavidweng/sukiru/issues/160)) ([7e367d6](https://github.com/thedavidweng/sukiru/commit/7e367d6e3511d5c1f7ee341e10c0c3e85a842fa5))

## [1.25.0](https://github.com/thedavidweng/sukiru/compare/v1.24.0...v1.25.0) (2026-12-16)


### ✨ Features

* **mcp:** manage MCP servers across agents, including Antigravity ([0e7834a](https://github.com/thedavidweng/sukiru/commit/0e7834a92ffb00f695ffa2059187dd259ba001f2))

## [1.24.0](https://github.com/thedavidweng/sukiru/compare/v1.23.1...v1.24.0) (2026-12-14)


### ✨ Features

* **cli:** inspect and compress idle agent history on APFS ([b34a626](https://github.com/thedavidweng/sukiru/commit/b34a626f35103b8cc8f1101131f723150f204cde))

## [1.23.1](https://github.com/thedavidweng/sukiru/compare/v1.23.0...v1.23.1) (2026-12-13)


### 🐛 Bug Fixes

* **ui:** replace internal jargon in hook, plugin and site copy ([#144](https://github.com/thedavidweng/sukiru/issues/144)) ([2be36a4](https://github.com/thedavidweng/sukiru/commit/2be36a40474c6a2bb1e717d818491626c8462807))

## [1.23.0](https://github.com/thedavidweng/sukiru/compare/v1.22.0...v1.23.0) (2026-12-13)


### ✨ Features

* **cli:** diagnose and repair missing hook and MCP targets ([#148](https://github.com/thedavidweng/sukiru/issues/148)) ([f3cfeb5](https://github.com/thedavidweng/sukiru/commit/f3cfeb5938e4c8afe6b8e1b6879f763d48cf986e))


### 🐛 Bug Fixes

* **ci:** reject stale agent links and keep one package policy ([75d286e](https://github.com/thedavidweng/sukiru/commit/75d286e98f489d1865a48edbcd6152f9d5aa1da7))


### ♻️ Refactoring

* simplify core, CLI, plugin, and SwiftUI app internals ([#145](https://github.com/thedavidweng/sukiru/issues/145)) ([d9270c1](https://github.com/thedavidweng/sukiru/commit/d9270c1d7bf6baa177b010ba0af2441b4dc2a4d1))

## [1.22.0](https://github.com/thedavidweng/sukiru/compare/v1.21.0...v1.22.0) (2026-12-07)


### ✨ Features

* **ci:** enforce the SwiftPM and app-only Sparkle boundary ([#140](https://github.com/thedavidweng/sukiru/issues/140)) ([03b64f9](https://github.com/thedavidweng/sukiru/commit/03b64f9fe3923e18c53d404c773a38855446fa64))

## [1.21.0](https://github.com/thedavidweng/sukiru/compare/v1.20.0...v1.21.0) (2026-11-05)


### ✨ Features

* **hosts:** deploy global skills into installed agents ([#82](https://github.com/thedavidweng/sukiru/issues/82)) ([#126](https://github.com/thedavidweng/sukiru/issues/126)) ([f530a67](https://github.com/thedavidweng/sukiru/commit/f530a6752138c84cad3d42a2a980d9e7075182fc))
* **library:** move a skill between the installer ledgers ([#127](https://github.com/thedavidweng/sukiru/issues/127)) ([9833457](https://github.com/thedavidweng/sukiru/commit/98334577069b6fce96b6f1fbb2f02f779c27e5c5))
* **plugins:** support Hermes Agent plugins and scope rollback to config ([#117](https://github.com/thedavidweng/sukiru/issues/117)) ([2ccb473](https://github.com/thedavidweng/sukiru/commit/2ccb473cabd9138df0850d29927299cbb1c99859))
* **plugins:** support Hermes Agent plugins and scope rollback to config ([#124](https://github.com/thedavidweng/sukiru/issues/124)) ([8d3241a](https://github.com/thedavidweng/sukiru/commit/8d3241acbe6dade2f980f56d7e7fef759a794466))


### 🐛 Bug Fixes

* **ui:** finish list consistency and drop the description height probe ([#125](https://github.com/thedavidweng/sukiru/issues/125)) ([5cb212d](https://github.com/thedavidweng/sukiru/commit/5cb212de41ad7599a52e78c2f47bcf73043b3f38))
* **ui:** unify toolbar, list headers and empty states across surfaces ([#123](https://github.com/thedavidweng/sukiru/issues/123)) ([0b53ad0](https://github.com/thedavidweng/sukiru/commit/0b53ad05fe3063b3858e6cd312155c95833e9b58))


### ♻️ Refactoring

* **app:** observe AppState with @Observable ([e86686e](https://github.com/thedavidweng/sukiru/commit/e86686ee405e611f66498857bdcc3f1a7132483d))
* **app:** observe AppState with @Observable ([e86686e](https://github.com/thedavidweng/sukiru/commit/e86686ee405e611f66498857bdcc3f1a7132483d)), closes [#119](https://github.com/thedavidweng/sukiru/issues/119)

## [1.20.0](https://github.com/thedavidweng/sukiru/compare/v1.19.0...v1.20.0) (2026-11-03)


### ✨ Features

* **site:** list supported coding agents on homepage ([#114](https://github.com/thedavidweng/sukiru/issues/114)) ([67b24b3](https://github.com/thedavidweng/sukiru/commit/67b24b33494fcab6e2fe68e87c8e9cf7150535a2))
* **site:** show agent icons and reveal on homepage ([#116](https://github.com/thedavidweng/sukiru/issues/116)) ([4035fdc](https://github.com/thedavidweng/sukiru/commit/4035fdcc9411d0c24245b1bbaf70b6836860f5d2))


### 🐛 Bug Fixes

* **snapshots:** bound plugin capture to files hosts write ([0cfec5b](https://github.com/thedavidweng/sukiru/commit/0cfec5b81c5229f306dcb2a320cb2d5a113d851c))

## [1.19.0](https://github.com/thedavidweng/sukiru/compare/v1.18.0...v1.19.0) (2026-11-02)


### ✨ Features

* **plugins:** browse marketplaces within each host ([#112](https://github.com/thedavidweng/sukiru/issues/112)) ([8e16b0b](https://github.com/thedavidweng/sukiru/commit/8e16b0b4407cd969ee0820b8bea5c7ca117710a9))
* **plugins:** unify marketplace browsing across hosts ([6d05e18](https://github.com/thedavidweng/sukiru/commit/6d05e18c094fa93ae0f7d1a2755b7bb204475a83))


### 🐛 Bug Fixes

* **plugins:** keep the toolbar aligned with the plugin list ([c258053](https://github.com/thedavidweng/sukiru/commit/c2580533d75946453c9e0f73f5d18dbf67bd1ec9))


### ⚡ Performance

* **plugins:** read only the tail of the OpenCode log ([761f88b](https://github.com/thedavidweng/sukiru/commit/761f88b1bad370cc350cab37ead65ad1fe0f4ddc))

## [1.18.0](https://github.com/thedavidweng/sukiru/compare/v1.17.0...v1.18.0) (2026-11-01)


### ✨ Features

* **plugins:** manage Droid plugins and marketplaces natively ([#107](https://github.com/thedavidweng/sukiru/issues/107)) ([0dfba7c](https://github.com/thedavidweng/sukiru/commit/0dfba7cc018be210dc81d64b864238e87d0b9b1e))


### 🐛 Bug Fixes

* **ci:** keep CodeQL updates synchronized ([#104](https://github.com/thedavidweng/sukiru/issues/104)) ([eb067ed](https://github.com/thedavidweng/sukiru/commit/eb067edf905abd4fb28c02e17e560533a7a6c454))

## [1.17.0](https://github.com/thedavidweng/sukiru/compare/v1.16.0...v1.17.0) (2026-10-31)


### ✨ Features

* **sidebar:** list only agents installed on this Mac ([#102](https://github.com/thedavidweng/sukiru/issues/102)) ([a0db5c1](https://github.com/thedavidweng/sukiru/commit/a0db5c1686cbf0103ea6b68a7db11fd552dd7fd7))

## [1.16.0](https://github.com/thedavidweng/sukiru/compare/v1.15.0...v1.16.0) (2026-10-31)


### ✨ Features

* **sidebar:** group each agent's skills, plugins, hooks and MCP under one row ([#100](https://github.com/thedavidweng/sukiru/issues/100)) ([a5608db](https://github.com/thedavidweng/sukiru/commit/a5608db9951cbd793490b918d61862090ec8bfdd))

## [1.15.0](https://github.com/thedavidweng/sukiru/compare/v1.14.0...v1.15.0) (2026-10-31)


### ✨ Features

* **hosts:** follow skills 1.7.4 paths and detect five more agents ([#98](https://github.com/thedavidweng/sukiru/issues/98)) ([06e98d8](https://github.com/thedavidweng/sukiru/commit/06e98d842d7113c2a2dabf203a3400d65083e350))

## [1.14.0](https://github.com/thedavidweng/sukiru/compare/v1.13.0...v1.14.0) (2026-10-31)


### ✨ Features

* **library:** add icons for Grok, ZCode, oh-my-pi and seven more agents ([#96](https://github.com/thedavidweng/sukiru/issues/96)) ([2f27c9b](https://github.com/thedavidweng/sukiru/commit/2f27c9bc77180151319a9cc1d8add79fdbf257ee))
* **sidebar:** show only installed agents by default ([#95](https://github.com/thedavidweng/sukiru/issues/95)) ([b071f88](https://github.com/thedavidweng/sukiru/commit/b071f88342809eb3a7ed56d7cd08c0723e7399b0))

## [1.13.0](https://github.com/thedavidweng/sukiru/compare/v1.12.1...v1.13.0) (2026-10-30)


### ✨ Features

* **plugins:** browse the Antigravity marketplace and install from repositories ([#93](https://github.com/thedavidweng/sukiru/issues/93)) ([e150aa4](https://github.com/thedavidweng/sukiru/commit/e150aa4d070a136da016c137c3238161695ac466))

## [1.12.1](https://github.com/thedavidweng/sukiru/compare/v1.12.0...v1.12.1) (2026-10-30)


### 🐛 Bug Fixes

* **updates:** enable SUVerifyUpdateBeforeExtraction so the updater starts ([#90](https://github.com/thedavidweng/sukiru/issues/90)) ([4aa852d](https://github.com/thedavidweng/sukiru/commit/4aa852d10dc0fc64695efec37820efbaf29f3d60))

The built-in updater in 1.11.0 and 1.12.0 cannot start, so update those installs once with `brew upgrade --cask sukiru` or the DMG.

## [1.12.0](https://github.com/thedavidweng/sukiru/compare/v1.11.0...v1.12.0) (2026-10-30)


### ✨ Features

* **extensions:** manage agent add-ons, MCP servers and hooks natively ([#89](https://github.com/thedavidweng/sukiru/issues/89)) ([639c352](https://github.com/thedavidweng/sukiru/commit/639c35241ecc5338c95f261070fb374b2bfea01c))


### 🐛 Bug Fixes

* improve website accessibility and performance ([#84](https://github.com/thedavidweng/sukiru/issues/84)) ([ae0576d](https://github.com/thedavidweng/sukiru/commit/ae0576d140ae02644a465eb1947d249d22f55429))


### ⚡ Performance

* serve responsive hero screenshots ([#86](https://github.com/thedavidweng/sukiru/issues/86)) ([3fdd5c7](https://github.com/thedavidweng/sukiru/commit/3fdd5c7a876d844dce2785a01fa4ec1007f28ed6))

## [1.11.0](https://github.com/thedavidweng/sukiru/compare/v1.10.0...v1.11.0) (2026-10-27)


### ✨ Features

* **release:** ship separate arm64 and Intel builds; unblock release PRs ([#80](https://github.com/thedavidweng/sukiru/issues/80)) ([7be94c0](https://github.com/thedavidweng/sukiru/commit/7be94c061f5e39b8c565cb8ec8f7634ad7f83020))

## [1.10.0](https://github.com/thedavidweng/sukiru/compare/v1.9.0...v1.10.0) (2026-10-26)


### ✨ Features

* **updates:** update Sukiru in place through Sparkle ([#78](https://github.com/thedavidweng/sukiru/issues/78)) ([0da7a2b](https://github.com/thedavidweng/sukiru/commit/0da7a2b376e2785d9bc18cb5c435a31946150703))

## [1.9.0](https://github.com/thedavidweng/sukiru/compare/v1.8.0...v1.9.0) (2026-10-26)


### ✨ Features

* **plugins:** add Antigravity as a plugin host ([b0c33ef](https://github.com/thedavidweng/sukiru/commit/b0c33effd874eb3d242a10ca632501e5788ff2ae))

## [1.8.0](https://github.com/thedavidweng/sukiru/compare/v1.7.0...v1.8.0) (2026-10-26)


### ✨ Features

* **history:** bound snapshots and execution records ([fd24af8](https://github.com/thedavidweng/sukiru/commit/fd24af83c329fb82cd888321e7761c3a7a2bfafb))
* **hooks:** add, edit and disable hooks in documented sources ([1c3c2fa](https://github.com/thedavidweng/sukiru/commit/1c3c2fa489f15f011dbc0924f97a8bc44324dd7c))
* **plugins:** toggle Codex plugins through config.toml ([c9fa1b8](https://github.com/thedavidweng/sukiru/commit/c9fa1b8064dab0966100af9dbb78ab799e0ae525))
* **pnpm:** separate sources and permission observations ([ce779a5](https://github.com/thedavidweng/sukiru/commit/ce779a585752965ae6ef318d0a26384cd70c564b)), closes [#45](https://github.com/thedavidweng/sukiru/issues/45) [#48](https://github.com/thedavidweng/sukiru/issues/48)
* **ui:** toggle full skill descriptions in inspector ([72ae67a](https://github.com/thedavidweng/sukiru/commit/72ae67a3f5bc78868df341e8b9bb2b4a97fbd629))


### 🐛 Bug Fixes

* **health:** preserve pnpm placement boundaries ([759abb7](https://github.com/thedavidweng/sukiru/commit/759abb70025f7384d9a4f6174c62307ad1f0dfb6)), closes [#46](https://github.com/thedavidweng/sukiru/issues/46)
* **plugins:** treat unlisted Claude plugins as disabled ([9a92008](https://github.com/thedavidweng/sukiru/commit/9a92008ce1a1f79faa5783fa7644a7a09d6f0d68))
* **pnpm:** report stale links in empty inventories ([bdafe02](https://github.com/thedavidweng/sukiru/commit/bdafe0205745048a2e2ffcf4e02caf6428752b2c))
* **ui:** bound long skill descriptions in form rows ([6e3d92a](https://github.com/thedavidweng/sukiru/commit/6e3d92aa730b074d0ef6a1a83f74fe7489c45672)), closes [#74](https://github.com/thedavidweng/sukiru/issues/74)
* **yaml:** accept compact JSON flow values ([6975c57](https://github.com/thedavidweng/sukiru/commit/6975c5756f52f2dc6b2ef9803339acfc36104333)), closes [#75](https://github.com/thedavidweng/sukiru/issues/75)


### 📝 Documentation

* **adr:** adopt native-first writes and bounded history ([a724b2c](https://github.com/thedavidweng/sukiru/commit/a724b2cb4ea4e3e223c22dd2230938e6f05ebebf))
* **plugins:** record complete parent acceptance evidence ([0c9bb56](https://github.com/thedavidweng/sukiru/commit/0c9bb569e6c17293ee8d287161ea69f39e8b3a7c)), closes [#14](https://github.com/thedavidweng/sukiru/issues/14) [#31](https://github.com/thedavidweng/sukiru/issues/31) [#36](https://github.com/thedavidweng/sukiru/issues/36)

## [1.7.0](https://github.com/thedavidweng/sukiru/compare/v1.6.0...v1.7.0) (2026-10-20)


### ✨ Features

* **cursor:** support pinned marketplace refs ([d93cb83](https://github.com/thedavidweng/sukiru/commit/d93cb83414d4898d51a63df07c22fa300d8306ec))
* **cursor:** support pinned marketplace refs ([103c11c](https://github.com/thedavidweng/sukiru/commit/103c11cbd393522d78ede61bd9f8fc03b8dbb363))
* recognize pnpm-owned skills safely ([7d4ab99](https://github.com/thedavidweng/sukiru/commit/7d4ab9916595bf327742e59c9cfc2ba7e4efbbba))
* recognize pnpm-owned skills safely ([#67](https://github.com/thedavidweng/sukiru/issues/67)) ([c2c38a1](https://github.com/thedavidweng/sukiru/commit/c2c38a1540a4f6715baf9469065155b50f259e60))


### 🐛 Bug Fixes

* **cursor:** use structured marketplace registrations ([#62](https://github.com/thedavidweng/sukiru/issues/62)) ([fea25ae](https://github.com/thedavidweng/sukiru/commit/fea25ae5c24b6b7e2e9d82b825dc3eb59d0eff7a))
* isolate offline UI fixtures and verify Cursor preview ([4c64753](https://github.com/thedavidweng/sukiru/commit/4c64753d605a2fec6a73526832fdaf9ba5b6f6d5))
* isolate offline UI fixtures and verify Cursor preview ([4a6d6cb](https://github.com/thedavidweng/sukiru/commit/4a6d6cb55d990528fd3c422c5bb36338eb27b8d0))
* **yaml:** preserve quoted frontmatter and hook mapping keys ([48de61c](https://github.com/thedavidweng/sukiru/commit/48de61ce8e720c97c939e39aa7e1aa138bc821ba))
* **yaml:** preserve quoted mapping keys ([4cd0d87](https://github.com/thedavidweng/sukiru/commit/4cd0d872d1a14f5c5899831a679d7153832ed6e0))

## [1.6.0](https://github.com/thedavidweng/sukiru/compare/v1.5.2...v1.6.0) (2026-10-17)


### ✨ Features

* **ui:** unify skill multi-selection ([2c429a7](https://github.com/thedavidweng/sukiru/commit/2c429a7a01c6bcd1c7c6499b025922257e397567))
  Library, Discover, Health findings, and repository installation support Shift
  ranges and Command-click toggles. Group Library actions and Quick Look target
  the selection; selected Health fixes and search installs share reviewed batches.


### 📝 Documentation

* describe verified notarized releases ([#59](https://github.com/thedavidweng/sukiru/issues/59)) ([d13baec](https://github.com/thedavidweng/sukiru/commit/d13baec3265884ec41ac4b87a7b2d9039c129396))

## [1.5.2](https://github.com/thedavidweng/sukiru/compare/v1.5.1...v1.5.2) (2026-10-17)


### 🐛 Bug Fixes

* **release:** require Developer ID signing and notarization ([#56](https://github.com/thedavidweng/sukiru/issues/56)) ([ebde962](https://github.com/thedavidweng/sukiru/commit/ebde962ba6903410a804b625ab153898bf837ef1))

## [1.5.1](https://github.com/thedavidweng/sukiru/compare/v1.5.0...v1.5.1) (2026-10-11)


### ♻️ Refactoring

* split agent guidance and replace CLI argument parser ([#54](https://github.com/thedavidweng/sukiru/issues/54)) ([0c7248b](https://github.com/thedavidweng/sukiru/commit/0c7248bacfc280ef73ec53e041cf6e34dc633882))

## [1.5.0](https://github.com/thedavidweng/sukiru/compare/v1.4.0...v1.5.0) (2026-10-09)


### ✨ Features

* **site:** serve the site at sukiru.blahaj.uk ([43803b2](https://github.com/thedavidweng/sukiru/commit/43803b2d463846a8e13da5cef2cd1c218230ccdf))

## [1.4.0](https://github.com/thedavidweng/sukiru/compare/v1.3.0...v1.4.0) (2026-10-05)


### ✨ Features

* **cli:** ship first-class maintenance commands ([#30](https://github.com/thedavidweng/sukiru/issues/30)) ([65c0bbb](https://github.com/thedavidweng/sukiru/commit/65c0bbb1005047a80e6d316b55935f81baf6bc80))
* **hooks:** audit and safely clean agent hooks ([cfdd77a](https://github.com/thedavidweng/sukiru/commit/cfdd77adff46142f563c06c1f491eabbf724c043)), closes [#29](https://github.com/thedavidweng/sukiru/issues/29)
* **library:** add AiderDesk, CodeMaker, and iFlow CLI icons ([3df74f4](https://github.com/thedavidweng/sukiru/commit/3df74f4c0179815a14ad911ca105f7ce66900db5))
* **plugins:** add protected native host plugin management ([8c72ead](https://github.com/thedavidweng/sukiru/commit/8c72ead5ff6351b85402eecbebd5a3a89b4b55b4))
* **plugins:** allow explicit consent to runtime and backend effects ([ed83b5d](https://github.com/thedavidweng/sukiru/commit/ed83b5d57760ab45e8a1bb859093f8623ef9d279))
* **plugins:** support Cursor inventory and protected lifecycle ([#31](https://github.com/thedavidweng/sukiru/issues/31)) ([38f6039](https://github.com/thedavidweng/sukiru/commit/38f60394c4ac255445e766b45bfe8b3bb8a79ded))
* **skills:** plan host-scoped bulk removal ([#32](https://github.com/thedavidweng/sukiru/issues/32)) ([ddd7f46](https://github.com/thedavidweng/sukiru/commit/ddd7f46cff3b7459a704c566ee0aa40f01059471))
* **ui:** customize sidebar sections and unify plugin controls ([46b14cb](https://github.com/thedavidweng/sukiru/commit/46b14cb68130b050c4624342430723e067a76c29))
* **ui:** remove skills from agent in Library ([#32](https://github.com/thedavidweng/sukiru/issues/32)) ([3244d76](https://github.com/thedavidweng/sukiru/commit/3244d76f1c596e43117dab3caa5384962c194612))
* **ui:** show live command output while a batch runs ([6c093db](https://github.com/thedavidweng/sukiru/commit/6c093db4910ebc7210bf3d14ce25d1680974a092))


### 🐛 Bug Fixes

* **build:** bundle the CLI under Contents/Helpers ([dbe45c8](https://github.com/thedavidweng/sukiru/commit/dbe45c8e52b361bcd570611a3b9bed1e7c3bdc4c))
* **health:** detect host skill name collisions ([86444d2](https://github.com/thedavidweng/sukiru/commit/86444d222026409845616c3bcf8bc6eea3f41ecb))
* **plugins:** close host lifecycle gaps and add spec coverage ([11c16b6](https://github.com/thedavidweng/sukiru/commit/11c16b649182150b77dc992330d41220cd8ed9e9))
* **plugins:** preserve linked state and incomplete execution evidence ([95ed27e](https://github.com/thedavidweng/sukiru/commit/95ed27ec8abb98d61d25dd9b870f5cbe02579b45))
* **ui:** reorder sidebar plugin hosts with a native list ([d12c191](https://github.com/thedavidweng/sukiru/commit/d12c191133dab09a8d29bfef7b32466a13cc78bd))
* **ui:** separate plugins per host in the sidebar ([601a95e](https://github.com/thedavidweng/sukiru/commit/601a95e9b06f873eff1fa56fefd8c1e3b8446241))
* **ui:** simplify native plugin library and marketplace browsing ([7c441ee](https://github.com/thedavidweng/sukiru/commit/7c441ee96e32cf5c130a587095058e84fbd087e8))


### 📝 Documentation

* **plugins:** document the same-major version contract and new CLI options ([5cf7872](https://github.com/thedavidweng/sukiru/commit/5cf78726987904230868d5762131520d442098f7))

## [1.3.0](https://github.com/thedavidweng/sukiru/compare/v1.2.0...v1.3.0) (2026-10-03)


### ✨ Features

* **app:** align Discover search with skills.sh and fetch previews by slug ([db615d3](https://github.com/thedavidweng/sukiru/commit/db615d35a512d3c9031e563cc589a85cebcbbeb4))
* **app:** animate Health changes after a rescan ([e802f17](https://github.com/thedavidweng/sukiru/commit/e802f17e668bc2073f819a81b7ccc181b71e17d6))
* **app:** confirm rollbacks and deletions from Snapshot rows ([bb0703d](https://github.com/thedavidweng/sukiru/commit/bb0703ddc347bbae657ee9411a9ef4a468cac023))
* **app:** inspect the selected Health problem in the detail column ([e43b552](https://github.com/thedavidweng/sukiru/commit/e43b552be64a920bd811ee98a1967ac763225d25))
* **app:** queue Health repairs in a cart, match orphan sources, delete snapshots ([5b9d54d](https://github.com/thedavidweng/sukiru/commit/5b9d54d92360f22f92e1bb7b1f39e750ea127fa8))
* **hosts:** refresh the host table to skills 1.7.0 ([6ae70d9](https://github.com/thedavidweng/sukiru/commit/6ae70d931963407b948822e174965ea897d2bbdd))
* **library:** add a context menu to Library skill rows ([48e0f9b](https://github.com/thedavidweng/sukiru/commit/48e0f9b42c3a97378bf3a91af3139dd2fe2bfbc7))
* **library:** check gh skills for updates and fix gh-only flows ([2a58703](https://github.com/thedavidweng/sukiru/commit/2a58703e187b4a5d32e2ab905d8ff0c0d6731627))
* **library:** pin, unpin, and restore files on GitHub-ledger skills ([50200e9](https://github.com/thedavidweng/sukiru/commit/50200e9cceb7c0aeace3f2e0c74439267e10b922))
* **library:** update, update all, and uninstall ledger-owned skills ([a46dd9b](https://github.com/thedavidweng/sukiru/commit/a46dd9b065b5eeb2b741228455e87aa95bc92e1e))
* **search:** install several skills from a typed repository ([7174434](https://github.com/thedavidweng/sukiru/commit/7174434a46551be6d1e0246d1de6e00e4b110689))


### 🐛 Bug Fixes

* **app:** keep whole-surface toolbar actions over the list column ([338de6b](https://github.com/thedavidweng/sukiru/commit/338de6bd0d9502f548f36acce6dee9d93ba6f311))
* **app:** polish Library lifecycle, pin, and install UI ([67af7a9](https://github.com/thedavidweng/sukiru/commit/67af7a95b9c60f393c9d36fb0a339f8b9e41bbe4))
* **app:** show problem explanations in full and give Notes its own icon ([ead826b](https://github.com/thedavidweng/sukiru/commit/ead826bea1545c3fd4919924593bfdfedb811784))
* **app:** show problem explanations inline instead of in a popover ([5b490af](https://github.com/thedavidweng/sukiru/commit/5b490af25e15075b5a848063b2de7bc1614a82e2))
* **app:** write messages as plain sentences instead of dash asides ([bad8e17](https://github.com/thedavidweng/sukiru/commit/bad8e17165e63e8b5c414bf98b48bfdac5cc8a7c))
* **health:** match Library's title bar and toolbar ([4bcf4cb](https://github.com/thedavidweng/sukiru/commit/4bcf4cb82c0d37dc116c431074d8280dd67c8db9))
* **ownership:** recognize gh companion records in the Vercel global lock ([7032a95](https://github.com/thedavidweng/sukiru/commit/7032a9581575b1c3c83dc220cdb7e5c02042de71))


### 📝 Documentation

* add the main window screenshot to the README and website ([c231edb](https://github.com/thedavidweng/sukiru/commit/c231edbe2ffbe537e18a0b5f485b84b375cb06bf))
* encode the screenshot losslessly so text stays sharp ([6569136](https://github.com/thedavidweng/sukiru/commit/656913619ed9397e41da9a961898346a22ea305a))
* replace the screenshot with the correct capture ([65835d9](https://github.com/thedavidweng/sukiru/commit/65835d95836c46744bb2e7f6c20efa884ff5643f))
* **site:** add the Open Graph and GitHub social preview images ([017eda3](https://github.com/thedavidweng/sukiru/commit/017eda3c7537493e5ce78e8c840927388cdc22d7))
* **site:** replace the hero shrink with a sort-into-place intro ([22a2b8f](https://github.com/thedavidweng/sukiru/commit/22a2b8f9963c6ddc73906e785b32b75e0c287b38))
* use the full-resolution original screenshot as lossless WebP ([7eb5fc2](https://github.com/thedavidweng/sukiru/commit/7eb5fc212253eb8b0164a17d073215798e082368))
* use the original JPEG screenshot ([64d829f](https://github.com/thedavidweng/sukiru/commit/64d829fd62d52ddddad56da2d2d180e883732acd))

## [1.2.0](https://github.com/thedavidweng/sukiru/compare/v1.1.0...v1.2.0) (2026-10-02)


### ✨ Features

* **app:** give every surface the system toolbar treatment ([8dcd9b5](https://github.com/thedavidweng/sukiru/commit/8dcd9b5139a6e5ced75a812b67de6998e0751c80))
* **health:** move problem explanations into an info popover ([28eb913](https://github.com/thedavidweng/sukiru/commit/28eb913de11a6f738edca0b1ffb04aeb8f4368de))
* **installers:** run the skills CLI on demand through npx ([395171b](https://github.com/thedavidweng/sukiru/commit/395171b1fc79a3a5d767d5c0557a20c50eecc9f7))
* **library:** add icons for 27 more agents ([dcdfc4b](https://github.com/thedavidweng/sukiru/commit/dcdfc4be744a17459e1a8f1c5aa7d40d6293b136))


### 🐛 Bug Fixes

* **library:** show the attention marker after the agent icons ([f269d64](https://github.com/thedavidweng/sukiru/commit/f269d640f89ba8cbcb2a8edf6f6e9fcca7652277))

## [1.1.0](https://github.com/thedavidweng/sukiru/compare/v1.0.0...v1.1.0) (2026-10-01)


### ✨ Features

* **health:** flag and remove leftover folders of uninstalled agents ([bbf8591](https://github.com/thedavidweng/sukiru/commit/bbf8591c4cb6b6dc6a304601e51d806d40d65b34))
* **health:** flag locked skills missing their shared copy ([93bcc02](https://github.com/thedavidweng/sukiru/commit/93bcc029fe6bfdbb7291f6be8a41cb522cc6ebe9))


### 🐛 Bug Fixes

* **app:** keep surface headers at the top and show full problem explanations ([c01d397](https://github.com/thedavidweng/sukiru/commit/c01d397f46afc57236afc4a0977e013772b3288d))
* **health:** filter findings by scope instead of host folder ([909bd46](https://github.com/thedavidweng/sukiru/commit/909bd46f30c6190d9dfa6576da4d79a2ba0dacc1))

## [1.0.0](https://github.com/thedavidweng/sukiru/compare/v1.0.0...v1.0.0) (2026-10-01)


### ✨ Features

* add SwiftUI app shell via XcodeGen (Sukiru.app) ([a1c7ed2](https://github.com/thedavidweng/sukiru/commit/a1c7ed2baf680fc6d8ceacb5d5324ad2ccdf5846))
* **cli:** add scan and capabilities commands with environment overrides ([a3394c1](https://github.com/thedavidweng/sukiru/commit/a3394c18744231f049372ecc33a52017c2c8b7f1))
* **cli:** wire the scan engine to real capabilities with user-scope dedup ([bbb266d](https://github.com/thedavidweng/sukiru/commit/bbb266de95a572e5b8de78d24da70cceaebcfbc6))
* detect installer capabilities with unavailable reasons and caching ([08c95d8](https://github.com/thedavidweng/sukiru/commit/08c95d81ab42becd6d89a804a65f774451057562))
* find Node.js installed through version managers ([240fab7](https://github.com/thedavidweng/sukiru/commit/240fab70923600e71f10d5c2558228a7e30ac5a5))
* **health:** add detection rules with severities and evidence ([55bedd5](https://github.com/thedavidweng/sukiru/commit/55bedd51e1bbcfc9565885900bb8320e70f87ae0))
* **health:** explain the blast radius of dangerous removals ([be496f9](https://github.com/thedavidweng/sukiru/commit/be496f9e98ca4be9d2ea026daa1080d4fb408bb0))
* never download or update the skills CLI without asking ([bb1d6c4](https://github.com/thedavidweng/sukiru/commit/bb1d6c4c64e490b2f1538800945b79031afd2631))
* problem-first health with one-click fixes ([4e4c695](https://github.com/thedavidweng/sukiru/commit/4e4c6958305622003127b5127f10fa78b8d88f36))
* redesign the app icon around the katakana ス ([92e79b3](https://github.com/thedavidweng/sukiru/commit/92e79b3749fb59ccc7e32d8ac50a211666afab5e))
* release packaging, CI, and Homebrew distribution ([e9b8568](https://github.com/thedavidweng/sukiru/commit/e9b8568500bc7186de10001b53af6dee05149ccc))
* **repair:** add post-run diff and one-click rollback ([dadf511](https://github.com/thedavidweng/sukiru/commit/dadf511a5eaabeb94d4049c6451859e365645606))
* **repair:** add snapshot capture, restore, and retention ([ae155b1](https://github.com/thedavidweng/sukiru/commit/ae155b105c99f94f40a8fe2df22e876b83949d38))
* **repair:** build command batches from user decisions ([ce4e6c4](https://github.com/thedavidweng/sukiru/commit/ce4e6c4471cbae126494ce643c6fd81a0d91a78a))
* **repair:** execute batches serially through the official CLIs ([b1ce3d0](https://github.com/thedavidweng/sukiru/commit/b1ce3d045a82d4f15fc40dd5b6bf703bfac318b4))
* **scan:** add the 56-host table, host detection, and workspace enumeration ([ced73ca](https://github.com/thedavidweng/sukiru/commit/ced73ca25b00091a60f2daf1dd876fbb74c6eb5b))
* **scan:** discover placements, symlinks, and broken links ([72d9a75](https://github.com/thedavidweng/sukiru/commit/72d9a751afe4c52042688a2503520cafaabebbaa))
* **scan:** hash skill content with byte-exact computedHash parity ([571dea3](https://github.com/thedavidweng/sukiru/commit/571dea3e0c1b19c45f1363fd81fb2530ba843b65))
* **scan:** never mark hash-explained placements as ambiguous ([6dd5210](https://github.com/thedavidweng/sukiru/commit/6dd5210fe986d41ba218a580ea40e625f6ae32bc))
* **scan:** parse frontmatter, GitHub provenance, and Vercel lockfiles ([4d351f9](https://github.com/thedavidweng/sukiru/commit/4d351f9542ada267539bc84a5e067b19e3a87f5c))
* **scan:** resolve four-state ownership and surface provenance ([ecf0f6c](https://github.com/thedavidweng/sukiru/commit/ecf0f6cec1f8d6dbf11c68663845f35ed0287c7b))
* search, preview, and install skills in the app ([e01a4a2](https://github.com/thedavidweng/sukiru/commit/e01a4a284b2ac7e248b590a2eabdb091b792364d))
* standard Settings scene and window toolbar ([7c0ee0b](https://github.com/thedavidweng/sukiru/commit/7c0ee0bd468a1c2515352a2475244c7679779e9a))
* **ui:** add app navigation and the health fixture corpus ([ec1051a](https://github.com/thedavidweng/sukiru/commit/ec1051a6b0232ba71996b2ceda9d5e3478da220b))
* **ui:** add Health with grouped findings, evidence, and workspace filter ([36b576e](https://github.com/thedavidweng/sukiru/commit/36b576e162e28f53694be9b6e3b511380cac883d))
* **ui:** add Library with host presence, provenance, and finding links ([5a5152c](https://github.com/thedavidweng/sukiru/commit/5a5152cc94c1783affffcecf85936e46c2fed58f))
* **ui:** add Pending Changes and Snapshots ([6dcfecd](https://github.com/thedavidweng/sukiru/commit/6dcfecdb27ae3b7b5c32b2e92f08bb9874bf71bb))
* **ui:** add Quick Look, Refresh, and the installer capability panel ([c581fb1](https://github.com/thedavidweng/sukiru/commit/c581fb137b1f94f135a287092f537dbf7605e7dc))
* **ui:** adopt first-party library layout and functional settings ([bb09136](https://github.com/thedavidweng/sukiru/commit/bb09136c425766623f2322b8e840af9ea5f3a126))
* **ui:** complete English and Chinese localization and keyboard access ([4b9cc71](https://github.com/thedavidweng/sukiru/commit/4b9cc71727e6c657c3e4c138d7f81ed1e38597d9))
* **ui:** implement native Focus library ([ebe231f](https://github.com/thedavidweng/sukiru/commit/ebe231fc622b8e15a151a200af3429cdc4f13dda))
* **ui:** refine native library and detail views ([c96bc96](https://github.com/thedavidweng/sukiru/commit/c96bc96e6a9417b13054fb0a09cb060321311038))


### 🐛 Bug Fixes

* make the app icon visible on light backgrounds ([930afd3](https://github.com/thedavidweng/sukiru/commit/930afd37a610de98eebdfa1f887d11d79c52bbcd))
* rollback preserves pre-existing empty container dirs ([d91234d](https://github.com/thedavidweng/sukiru/commit/d91234d898e14a9212897f569d851eb6e45c0409))
* **scan:** address review findings and a copy-mode false positive ([c5c01bb](https://github.com/thedavidweng/sukiru/commit/c5c01bb7d4e505a14f97df21216cc6a33cdf3c1d))
* **scan:** preserve unknown lock fields in scan output ([0921781](https://github.com/thedavidweng/sukiru/commit/0921781014b6a201d28a1e4920d4b2e7997a17a7))
* **test:** keep the adoption fixture home directory in git ([abea75a](https://github.com/thedavidweng/sukiru/commit/abea75a009943e41afc8d309c0c8819ccb1cc17a))
* **test:** match real rustc Debug quoting in symlink fixture digests ([a0ba6fa](https://github.com/thedavidweng/sukiru/commit/a0ba6fafdee8c8e40405ae04409c59dfe1c03cdb))
* **tests:** persist empty fixture dirs with .gitkeep ([#8](https://github.com/thedavidweng/sukiru/issues/8)) ([0637256](https://github.com/thedavidweng/sukiru/commit/063725682f04c0892111d4a6688d8e04172d7560))
* **ui:** add a View menu command to reveal findings in Library ([7db51bc](https://github.com/thedavidweng/sukiru/commit/7db51bc14f1e3f86ad778f050f849207e6a9d6a4))
* **ui:** refine native library and agent identity ([57ae21b](https://github.com/thedavidweng/sukiru/commit/57ae21b38281916f1cf814c16a77a5934efce8a9))


### ⚡ Performance

* **app:** derive Health state once per change, not per render ([dc75aa0](https://github.com/thedavidweng/sukiru/commit/dc75aa0d780f06eb2dc67298b04dfc0e4ebfad8d))
* **scan:** read each skill directory once and probe CLIs concurrently ([0470b9f](https://github.com/thedavidweng/sukiru/commit/0470b9f422d945465baff561453755602676046e))


### ♻️ Refactoring

* clean Swift code and app footprint ([8981889](https://github.com/thedavidweng/sukiru/commit/898188939e363c094355074ec0d921b293e851e3))
* replace internal planning references with plain explanations ([e891dd5](https://github.com/thedavidweng/sukiru/commit/e891dd57fb9013e59e92ad791deac2e6f7c3da9f))
* **ui:** attach commands to main window scene ([e4ea033](https://github.com/thedavidweng/sukiru/commit/e4ea0336856c5b6644c135c5fca9fd375f87dce9))


### 📝 Documentation

* add ADR-0006 on the pure-Swift native red line ([e4da727](https://github.com/thedavidweng/sukiru/commit/e4da72797bb8ebd18a6825091dbaa3a4634f08c7))
* add website, Chinese README, and privacy policy ([cae53af](https://github.com/thedavidweng/sukiru/commit/cae53af08354f7e352671b095cc0359b833baa58))
* README reflects shipped scan, health UI, and repair ([f9d3a01](https://github.com/thedavidweng/sukiru/commit/f9d3a01dd2ce9506a68a86a9bcaf4da1fcb2740d))
* record the pivot to Sukiru with ADRs, glossary, and collision matrix ([e1209e0](https://github.com/thedavidweng/sukiru/commit/e1209e09fa0b8688c4e23fc8b818d89f4e9ae835))
* remove archived Rust product plans from main ([51ff8c1](https://github.com/thedavidweng/sukiru/commit/51ff8c1f352c6337a04c0033079488a01d5f2ac5))
* translate documentation to English and add community files ([4eb9082](https://github.com/thedavidweng/sukiru/commit/4eb9082baecd07436dc5dcb04cc6623634c9aa4f))


### 🔧 Chores

* release 1.0.0 from the Swift rewrite ([4dc5735](https://github.com/thedavidweng/sukiru/commit/4dc5735d35e1ceb66e20a2fbaeddaf5cf3fe8d44))
