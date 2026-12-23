# Licensing

This repository uses scoped licensing. The root [`LICENSE`](../LICENSE) grants
the MIT License for original BDIH material authored for this repository.

## MIT Scope

Unless a file states otherwise, the root MIT License applies to original
material in these paths:

```text
scripts/
tests/
metadata/
docs/
HelperScript.sh/
BDIH-HelperProgram/
README.MD
.gitignore
LICENSES/ARTIFACT-README.md
LICENSES/README.md
```

Generated wrapper scripts emitted by `scripts/common/package.sh` are also
covered by the root MIT License.

## Wine-Derived Scope

The root MIT License does not relicense Wine, CrossOver, DWProton, or code
derived from them. The following material retains its upstream copyright and
license terms:

```text
patches/
sources/                 generated patched source trees
third_party/             generated third-party worktrees
```

Wine and Wine-derived patch content is distributed under the GNU Lesser
General Public License version 2.1 or later unless a more specific upstream
license applies. See [`LGPL-2.1-or-later.txt`](LGPL-2.1-or-later.txt). Imported
patches retain their original author attribution and upstream terms.

The v2 shared-texture change adapts FurkanDGN's Wine mfplat patch.
See [the upstream MIT notice](MIT-FurkanDGN.txt).

## Runtime Components

This directory also documents third-party software redistributed by packaged
Wine runtimes.

`scripts/common/package.sh` builds an artifact-specific license bundle at:

```text
<WINE_ROOT>/share/licenses/
```

The bundle contains:

- license and notice files from the exact patched Wine or CrossOver source
  tree used for the build;
- DWProton, Proton, and Steamworks SDK terms when Proton extras are included;
- Homebrew formula versions, source URLs, SPDX SBOMs, formula recipes,
  sanitized installation receipts, and installed license or notice files for
  copied dynamic libraries;
- the DXMT license, sibling notices, and runtime-provided component license
  bundle when DXMT is explicitly bundled.

See [`docs/build/licensing.md`](../docs/build/licensing.md) for the release
checklist and corresponding-source requirements. A third-party license always
takes precedence over the root MIT License for the component it covers.
