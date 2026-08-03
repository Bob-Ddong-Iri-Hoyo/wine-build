# Third-Party Licenses

This runtime redistributes Wine and other third-party components. Each
component remains subject to its own license; no ownership of those components
is claimed by the runtime packager.

Original BDIH helper code and generated runtime wrappers are distributed under
the MIT License in `MIT-BDIH.txt`. That license does not apply to Wine or any
other third-party component.

## Directory Layout

- `source/` contains license, copying, copyright, and notice files from the
  exact patched Wine or CrossOver source tree used for this runtime.
- `dwproton/` contains DWProton, Proton, and Steamworks SDK terms when Proton
  extras are present.
- `homebrew/COMPONENTS.tsv` lists the Homebrew formula and version associated
  with every Homebrew runtime component copied into the package.
- `homebrew/<formula>/<version>/` contains the formula's SPDX SBOM, build
  recipe, sanitized installation receipt, and installed license or notice
  files.
- `dxmt/` contains the supplied DXMT license, sibling notices, and any nested
  runtime-provided component license bundle when DXMT is bundled.
- `BUILD-PROVENANCE.txt` identifies the runtime source line and patch set.
- `MIT-BDIH.txt` covers original BDIH helper code and generated wrappers.
- `BDIH-LICENSE-SCOPE.md` records the repository's license boundaries.

## Source Code

The SPDX documents record upstream source URLs and checksums for Homebrew
components. A public binary release must also provide the complete
corresponding source in the form required by each component's license. A URL
in this directory is provenance information, not by itself a substitute for
an applicable source-code distribution obligation.

Wine is distributed under the GNU Lesser General Public License version 2.1
or later. The packaged Homebrew FFmpeg build may be GPL-licensed depending on
its build options; use the exact `license` field in `homebrew/COMPONENTS.tsv`
and its bundled SPDX document rather than assuming an LGPL-only FFmpeg build.

This directory is a license and provenance aid, not legal advice.
