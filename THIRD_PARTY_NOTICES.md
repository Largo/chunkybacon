# Third-party notices

Chunky Bacon ships the components below. Each stays under its own license;
this file names them and says where their license texts are. The course's
own license is in the README.

## Ruby in the browser

| Component | Version | License | Files |
|---|---|---|---|
| [ruby.wasm](https://github.com/ruby/ruby.wasm) (`@ruby/4.0-wasm-wasi`) | 2.10.1 | MIT | `html/browser.script.iife.js` (loader, patched to fetch the local wasm), `html/ruby+stdlib.wasm` |
| [CRuby](https://www.ruby-lang.org/) 4.0 and its standard library, inside the wasm | 4.0 | Ruby License or BSD-2-Clause | `html/ruby+stdlib.wasm` |
| LibYAML, zlib, wasi-libc, OpenSSL, wasi-vfs, inside the wasm | as built by ruby.wasm | each its own | `html/ruby+stdlib.wasm` |

The complete notices for all of these - CRuby's COPYING and LEGAL, and the
license texts of LibYAML, zlib, wasi-libc, OpenSSL, wasi-vfs and ruby.wasm
itself - are the comment at the top of `html/browser.script.iife.js`, as
ruby.wasm distributes them. Keep that comment when updating the loader
(`tools/update_ruby_wasm.rb`).

The page shell (`html/shell/`) runs on a second Ruby, and the PicoRuby lesson on a
second instance of it (`html/picoruby_worker.js`):

| Component | Version | License | Copyright | Files |
|---|---|---|---|---|
| [PicoRuby](https://github.com/picoruby/picoruby).wasm (`@picoruby/wasm-wasi`) | 4.0.3 | MIT | 2020 HASUMI Hitoshi | `html/assets/picoruby/`: `init.iife.js` (loader, patched to read `text/picoruby`, `tools/patch_picoruby_loader.rb`), `picoruby.js`, `picoruby.wasm` and their `.gz` copies |

The license text, the npm tarball's integrity digest and the SHA-256 of
every file are in `html/assets/picoruby/NOTICE.md`, written by `tools/vendor_picoruby.rb`
with the runtime.

## Python in the browser (`html/assets/pyodide/`)

Loaded only by the PyCall lessons (html/pycall.rb), each with the packages it
imports (matplotlib and the seven wheels after it in the table only by the
matplotlib lesson, or a workshop program that imports it); put there by
`tools/vendor_pyodide.rb` from the official Pyodide release, the wheels checked
against the release's SHA-256.

| Component | Version | License | Files |
|---|---|---|---|
| [Pyodide](https://pyodide.org/) | 314.0.7 | MPL-2.0 | `pyodide.mjs`, `pyodide.asm.mjs`, `pyodide.asm.wasm` (+ `.gz`), `pyodide-lock.json` (cut down to the vendored packages), `package.json` |
| [CPython](https://www.python.org/) 3.14 and its standard library, inside Pyodide | 3.14 | PSF License | `pyodide.asm.wasm`, `python_stdlib.zip` |
| C libraries Pyodide builds in (zlib, bzip2, libffi, sqlite and others) | as built by Pyodide | each its own | `pyodide.asm.wasm` - see Pyodide's repository |
| [pandas](https://pandas.pydata.org/) | 3.0.2 | BSD-3-Clause | `pandas-3.0.2-…wasm32.whl` (license in its `dist-info/LICENSE`) |
| [NumPy](https://numpy.org/) | 2.4.6 | BSD-3-Clause, with bundled parts under their own licenses | `numpy-2.4.6-…wasm32.whl` (`dist-info/licenses/`) |
| [python-dateutil](https://github.com/dateutil/dateutil) | 2.9.0.post0 | Apache-2.0 or BSD-3-Clause | its wheel (`dist-info/LICENSE`) |
| [pytz](https://pythonhosted.org/pytz/) | 2026.1.post1 | MIT | its wheel (`dist-info/LICENSE.txt`) |
| [six](https://github.com/benjaminp/six) | 1.17.0 | MIT | its wheel (`dist-info/LICENSE`) |
| [SymPy](https://www.sympy.org/) | 1.14.0 | BSD-3-Clause, with bundled parts under their own licenses | `sympy-1.14.0-py3-none-any.whl` (`dist-info/licenses/LICENSE`, `AUTHORS`) |
| [mpmath](https://mpmath.org/) | 1.4.1 | BSD-3-Clause | its wheel (`dist-info/licenses/LICENSE`) |
| [scikit-learn](https://scikit-learn.org/) | 1.8.0 | BSD-3-Clause | `scikit_learn-1.8.0-…wasm32.whl` (`dist-info/licenses/COPYING`) |
| [SciPy](https://scipy.org/) | 1.18.0 | BSD-3-Clause, with bundled parts under their own licenses | `scipy-1.18.0-…wasm32.whl` (`dist-info/LICENSE.txt`, which lists the bundled parts) |
| [joblib](https://joblib.readthedocs.io/) | 1.5.3 | BSD-3-Clause | its wheel (`dist-info/licenses/LICENSE.txt`) |
| [threadpoolctl](https://github.com/joblib/threadpoolctl) | 3.6.0 | BSD-3-Clause | its wheel (`dist-info/licenses/LICENSE`) |
| [matplotlib](https://matplotlib.org/) | 3.10.8 | matplotlib License (PSF-based, BSD-compatible), © 2012- Matplotlib Development Team | `matplotlib-3.10.8-…wasm32.whl` (`dist-info/LICENSE`); further bundled parts below |
| [DejaVu fonts](https://dejavu-fonts.github.io/), inside matplotlib (`mpl-data/fonts/ttf/DejaVu*.ttf`, the default font of every chart) | as bundled | Bitstream Vera Fonts License (© 2003 Bitstream, Inc.; DejaVu changes public domain) and Arev Fonts License (© 2006 Tavmjong Bah) | `mpl-data/fonts/ttf/LICENSE_DEJAVU` in the wheel |
| [STIX fonts](https://www.stixfonts.org/), inside matplotlib (`mpl-data/fonts/ttf/STIX*.ttf`, converted to TTF by matplotlib) | as bundled | SIL OFL 1.1 (© 2001-2010 the STI Pub Companies; portions © MicroPress, Inc. and Elsevier, Inc.) | `mpl-data/fonts/ttf/LICENSE_STIX` in the wheel |
| Other fonts and font metrics inside matplotlib: Computer Modern (BaKoMa, `cm*.ttf`, `cm*.afm`), Humor Sans, the Adobe AFM metrics of the 14 PDF core fonts (`pdfcorefonts/`) and further PostScript metrics (`afm/`) | as bundled | each its own (the AFM metrics: Adobe's terms in `pdfcorefonts/readme.txt`) | the wheel's `mpl-data/fonts/`; matplotlib's `LICENSE/` folder in its source lists them |
| C/C++ libraries matplotlib builds in: [FreeType](https://freetype.org/) (`ft2font`), Agg (Anti-Grain Geometry), Qhull | as built by Pyodide | FreeType License (FTL); Agg's modified BSD license; Qhull license | in its `.so` files - see matplotlib's `LICENSE/` folder. Portions of this software are copyright © The FreeType Project (www.freetype.org). All rights reserved. |
| [contourpy](https://github.com/contourpy/contourpy) | 1.3.3 | BSD-3-Clause | its wheel (`dist-info/LICENSE`) |
| [cycler](https://github.com/matplotlib/cycler) | 0.12.1 | BSD-3-Clause | its wheel (`dist-info/LICENSE`) |
| [fontTools](https://github.com/fonttools/fonttools) | 4.62.1 | MIT, with bundled parts under their own licenses | its wheel (`dist-info/licenses/LICENSE`, `LICENSE.external`) |
| [kiwisolver](https://github.com/nucleic/kiwi) | 1.5.0 | BSD-3-Clause | its wheel (`dist-info/licenses/LICENSE`) |
| [packaging](https://github.com/pypa/packaging) | 26.1 | Apache-2.0 or BSD-2-Clause | its wheel (`dist-info/licenses/`) |
| [Pillow](https://python-pillow.github.io/) | 12.2.0 | MIT-CMU (the PIL license) | its wheel (`dist-info/licenses/LICENSE`) |
| C libraries Pillow builds in (libjpeg-turbo, libtiff, libwebp, FreeType, zlib) | as built by Pyodide | each its own (BSD-style, libtiff's, BSD-3-Clause, FTL, zlib) | in its `.so` files - see Pyodide's and Pillow's repositories |
| [pyparsing](https://github.com/pyparsing/pyparsing) | 3.3.2 | MIT | its wheel (`dist-info/licenses/LICENSE`) |

## Editor, 3D, fonts, sql.js, Herb and ruby2d

| Component | Version | License | Copyright | License text |
|---|---|---|---|---|
| [CodeMirror](https://codemirror.net/5/) with its Ruby mode | 5.65.16 | MIT | Marijn Haverbeke and others | header of `html/assets/codemirror.js`; https://codemirror.net/5/LICENSE |
| [three.js](https://threejs.org/) with OrbitControls | r184 | MIT | 2010-2026 three.js authors | `html/assets/three/LICENSE` |
| [sql.js](https://sql.js.org/) (SQLite in WebAssembly, loaded by the Sequel lesson; `tools/vendor_sqljs.rb`) | 1.14.2 | MIT | 2017 sql.js authors | `html/assets/sqljs/LICENSE` |
| [SQLite](https://sqlite.org/), inside sql.js | 3.49.1 | public domain | - | https://sqlite.org/copyright.html |
| [Atkinson Hyperlegible Next](https://github.com/googlefonts/atkinson-hyperlegible-next) | Google Fonts build | SIL OFL 1.1 | 2020-2024 The Atkinson Hyperlegible Next Project Authors | `html/assets/fonts/OFL-atkinson-hyperlegible-next.txt` |
| [Atkinson Hyperlegible Mono](https://github.com/googlefonts/atkinson-hyperlegible-next-mono) | Google Fonts build | SIL OFL 1.1 | 2020-2024 The Atkinson Hyperlegible Mono Project Authors | `html/assets/fonts/OFL-atkinson-hyperlegible-mono.txt` |
| [Shantell Sans](https://github.com/arrowtype/shantell-sans) | Google Fonts build | SIL OFL 1.1 | 2022 The Shantell Sans Project Authors | `html/assets/fonts/OFL-shantell-sans.txt` |
| [Outfit](https://github.com/Outfitio/Outfit-Fonts) | Google Fonts build (v15) | SIL OFL 1.1 | 2021 The Outfit Project Authors | `html/assets/fonts/OFL-outfit.txt` |
| [Herb](https://herb-tools.dev) for the browser (`@herb-tools/browser`: libherb and its Prism as WebAssembly) | 0.10.3 | MIT | 2024-2025 Marco Roth | `html/assets/herb/LICENSE-herb.txt` |
| [Prism](https://github.com/ruby/prism) JavaScript files (`@ruby/prism`: deserialize, nodes, visitor) | 1.9.0 | MIT | 2022-present Shopify Inc. | `html/assets/herb/LICENSE-prism.md` |
| [ruby2d](https://www.ruby2d.com) - the gem's Ruby files (window, events, shapes, colours, text), joined unchanged into `html/assets/ruby2d/ruby2d.rb` by `tools/vendor_ruby2d.rb` (the lesson's `require "ruby2d"`; `html/ruby2d.rb`, the course's own code, stands in for its C extension) | 1.0.0 | MIT | 2026 Tom Black | `html/assets/ruby2d/LICENSE.md` |

The fonts are subsets (latin, latin-ext) of the variable fonts Google Fonts
serves, unmodified otherwise. `chunky-box-drawing.woff` next to them (box
drawing and block characters for the code font) is not third-party: it is
generated by `tools/build_box_font.rb` and part of the course's code (MIT).

## The foxes

| Work | License | Author | Files |
|---|---|---|---|
| The two cartoon foxes of the chunky bacon strip (`the.foxes-4c.png`, chapter 3 of [why's (poignant) guide to Ruby](https://poignantguide.net/ruby/)): traced to SVG, split into foxes, mouths and lettering, and animated; the speech balloons are redrawn around _why's own lettering (`tools/why_foxes/`) | [CC BY-SA 2.5](https://creativecommons.org/licenses/by-sa/2.5/) | why the lucky stiff | `html/assets/why-foxes/` - each file names the source and license in its `<desc>` |

The adapted drawings stay under CC BY-SA 2.5. The footer credits them in all
three languages (`footerLicense` in `html/lessons.js`).

## Spinel and clang (`html/assets/spinel/`, built on deploy)

Lessons `spinel` and `fluxpinel` only. Not in git: `tools/build_spinel.rb` (with `tools/build_fluxpinel.rb`) builds them on the host
from the versions pinned in `tools/spinel.json`, and writes the license
texts and a `NOTICE.md` naming each component into the build's folder
(`html/assets/spinel/<stamp>/`), where they are served next to the files.
The build runs clang through the [wasmtime](https://github.com/bytecodealliance/wasmtime-rb)
gem (Apache-2.0 WITH LLVM-exception), installed into `.cache/spinel/gems`
on the host; it is a tool of the build and not served.

| Component | Version | License | Copyright | License text (in the build) |
|---|---|---|---|---|
| [Spinel](https://github.com/matz/spinel), the compiler (`spinel.wasm`), its runtime archive, builtins and packages (`spinel-files.tar`) | the commit in `tools/spinel.json` | MIT | 2024- Yukihiro Matsumoto | `LICENSE-spinel.txt` |
| [Fluxpinel](https://github.com/matz/spinel/tree/master/fluxpinel), the interpreter on Spinel's runtime (`fluxpinel.wasm`), its Ruby and Spinel's builtins and packages (`fluxpinel-files.tar`) - lesson `fluxpinel` | the commit in `tools/spinel.json` | MIT | 2026 HASUMI Hitoshi | `LICENSE-fluxpinel.txt` |
| [Prism](https://github.com/ruby/prism), compiled into `spinel.wasm` and `fluxpinel.wasm` | 1.9.0 | MIT | 2022-present Shopify Inc. | `LICENSE-prism.md` |
| [YoWASP Clang/LLD](https://yowasp.org) (`@yowasp/clang`: LLVM, Clang and LLD as WebAssembly, `clang/`) | 22.0.0-git20542-10 | ISC (the package); LLVM: Apache-2.0 WITH LLVM-exception | Catherine (whitequark); the LLVM project's contributors | `clang/README.md`, `LICENSE-llvm.txt` |
| [wasi-libc](https://github.com/WebAssembly/wasi-libc), clang's sysroot (`clang/llvm-resources.tar`), linked into every program the lesson builds | as in that package | Apache-2.0 WITH LLVM-exception, Apache-2.0 or MIT; parts: musl (MIT), cloudlibc (BSD-2-Clause), dlmalloc (CC0) | their authors | `LICENSE-wasi-libc.txt`, `LICENSE-wasi-libc-MIT.txt`, `COPYRIGHT-musl.txt`, `LICENSE-cloudlibc.txt` |

## The Ruboto lesson (`html/ruboto_sim/`, `html/assets/ruboto/`)

Lesson `ruboto` only. It runs on the JRuby above (the same `jruby.js`, whose
Android stand-ins are listed there); these files are in git.

| Component | Version | License | Copyright | Files |
|---|---|---|---|---|
| [Ruboto](https://github.com/ruboto/ruboto) 2 ([Largo/ruboto](https://github.com/Largo/ruboto)): `ruboto/base.rb`, `package.rb`, `activity.rb`, `widget.rb`, `toast.rb`, unchanged (`tools/vendor_ruboto.rb`) | 5cfbee3 | MIT | 2011 Daniel Jackoway, Charles Nutter, Scott Moyer, Uwe Kubosch | `html/ruboto_sim/vendor/ruboto/`; license text `html/ruboto_sim/vendor/LICENSE`; record `html/ruboto_sim/vendor/VENDOR.txt` |
| Photos of NASA ([images.nasa.gov](https://images.nasa.gov/)), resized: AS08-14-2383 (Earthrise), AS17-148-22727 (The Blue Marble), AS11-40-5903 (Aldrin on the Moon), 6900540 (Saturn V, Apollo 11 launch), iss058e005282 (aurora), iss072e057797 (Hurricane Milton) | - | public domain (NASA imagery is not copyrighted; NASA asks for credit, and that it not be used to imply endorsement) | Credit: NASA | `html/assets/ruboto/drawable/*.jpg` |

## The JRuby lesson (`html/assets/jruby/`, `html/assets/jruby-swing/`, put there on deploy)

Lesson `jruby` only, loaded when it opens (the TeaVM part) or when its bonus
button is clicked (the CheerpJ part). Not in git: `tools/vendor_jruby.rb` and
`tools/vendor_jruby_swing.rb` put the files there on the deploy host, checked
against the SHA-256 pins in `tools/jruby.json` and `tools/jruby_swing.json`,
and write a `NOTICE.md` / `VERSION.txt` into the folder.

| Component | Version | License | Copyright | Files |
|---|---|---|---|---|
| [JRuby](https://www.jruby.org/), compiled to JavaScript by TeaVM (a modified build: [Largo/jruby-teavm](https://github.com/Largo/jruby-teavm) at commit 730d53b plus `tools/jruby-teavm-lesson.patch`, as `tools/jruby.json` says) | 10.1.2.0 | EPL-2.0, or GPL-2.0, or LGPL-2.1 (the recipient's choice) | the JRuby team and contributors | `html/assets/jruby/jruby.js`, `stdlib.zip`; license text `html/assets/jruby/COPYING.jruby`; source of the changes `html/assets/jruby/jruby-teavm-lesson.patch` |
| [TeaVM](https://teavm.org/) runtime and class library, inside `jruby.js` | 0.16.0 | Apache-2.0 | Alexey Andreev and contributors | `html/assets/jruby/jruby.js` |
| [jackson-core](https://github.com/FasterXML/jackson-core), inside `jruby.js` | 2.18.2 | Apache-2.0 (its shaded FastDoubleParser: MIT) | Copyright 2007-, Tatu Saloranta (tatu.saloranta@iki.fi); its NOTICE: "Jackson is a high-performance, Free/Open Source JSON processing library. It was originally written by Tatu Saloranta (tatu.saloranta@iki.fi), and has been in development since 2007. It is currently developed by a community of developers." | `html/assets/jruby/jruby.js` |
| [ZXing](https://github.com/zxing/zxing) core, inside `jruby.js` | 3.5.4 | Apache-2.0 | ZXing authors | `html/assets/jruby/jruby.js` |
| the [json](https://github.com/ruby/json) gem's Java extension, inside `jruby.js` | 2.21.2 | Ruby License or BSD-2-Clause | Florian Frank and contributors | `html/assets/jruby/jruby.js`, `stdlib.zip` |
| `lesson.Quakes`, the lesson's Java loop, inside `jruby.js` | - | as the course | - | `html/assets/jruby/jruby.js` (its source is shown in the lesson) |
| The Ruboto lesson's Android stand-ins (`android.*`, `org.ruboto.RubotoActivity`/`ScriptInfo`/`RubotoDialog`, the app's `R`, `org.chunkybacon.sim.*`), written for the course, inside `jruby.js` | - | as the course | - | `html/assets/jruby/jruby.js` (source in `jruby-teavm-lesson.patch`, `android-src/`) |
| The bonus: [JRuby](https://www.jruby.org/) `jruby-complete` (unmodified, from Maven Central) | 9.4.15.0 | EPL-2.0, or GPL-2.0, or LGPL-2.1 | the JRuby team and contributors | `html/assets/jruby-swing/jruby-complete-9.4.15.0.jar` (license texts inside the jar, `META-INF/`) |
| The bonus: `cheerpj-patch.jar`, one JRuby class (`ConstantField`) patched for CheerpJ, from [Largo/jruby-cheerpj](https://github.com/Largo/jruby-cheerpj) (source in its `patch/src/`) | 6e134ab | EPL-2.0, or GPL-2.0, or LGPL-2.1 (as JRuby) | the JRuby team; Largo | `html/assets/jruby-swing/cheerpj-patch.jar` |
| The bonus: `html/jruby_swing_boot.js`, the loader from [Largo/jruby-cheerpj](https://github.com/Largo/jruby-cheerpj) | 6e134ab | MIT | 2026 Largo | `html/jruby_swing_boot.js` |
| The bonus: [Glimmer DSL for Swing](https://github.com/AndyObtiva/glimmer-dsl-swing) and [Glimmer](https://github.com/AndyObtiva/glimmer), packed with the pure-Ruby gems they load (array_include_methods, awesome_print, concurrent-ruby, nested_inherited_jruby_include_package, os, puts_debuggerer: MIT; facets: BSD-2-Clause) | 0.0.5 / 2.5.5 | MIT (each gem as named) | Andy Maleh; the gems' authors | `html/assets/jruby-swing/glimmer-swing-gems.jar` (each gem's own files inside) |
| The bonus: [JFreeChart](https://www.jfree.org/jfreechart/) (unmodified, from Maven Central) | 1.5.6 | LGPL-2.1 | David Gilbert and contributors | `html/assets/jruby-swing/jfreechart-1.5.6.jar` |
| The bonus: [FlatLaf](https://www.formdev.com/flatlaf/) (unmodified, from Maven Central) | 3.7.2 | Apache-2.0 | FormDev Software GmbH | `html/assets/jruby-swing/flatlaf-3.7.2.jar` |

**CheerpJ** ([cheerpj.com](https://cheerpj.com/), Leaning Technologies Ltd.),
the JVM in WebAssembly the bonus runs on, is not bundled: `html/jruby_swing.html`
loads version 4.3 from Leaning Technologies' CDN (`cjrtnc.leaningtech.com`),
under the CheerpJ Community License, which this open-source course uses; it
shows its own "Community Edition" notice in the window area, and the page
credits it. The lesson's JRuby builds are under the copyleft licenses above,
and their complete sources are public: for `jruby.js` and `stdlib.zip`,
commit 730d53b of [Largo/jruby-teavm](https://github.com/Largo/jruby-teavm)
plus `tools/jruby-teavm-lesson.patch` in this repository (`git am` on that
commit; the same file is served next to `jruby.js`, and `tools/jruby.json`
pins its SHA-256 and the resulting tree); for `cheerpj-patch.jar`, commit
6e134ab of [Largo/jruby-cheerpj](https://github.com/Largo/jruby-cheerpj)
(`tools/jruby_swing.json`). The unmodified jars are JRuby's and Maven
Central's releases.
## The IronRuby lesson (`html/assets/ironruby/`, put there on deploy)

Lesson `ironruby` only, loaded only when it opens. Not in git:
`tools/vendor_ironruby.rb` copies the pinned build (`tools/ironruby.json`)
and the NuGet packages into place, with `NOTICE.md` and the license texts
(from `tools/ironruby-licenses/`) in `html/assets/ironruby/licenses/`,
served next to the files.

| Component | Version | License | Copyright | License text |
|---|---|---|---|---|
| [IronRuby](https://github.com/Largo/ironruby) (`IronRuby*.wasm`, `ironruby.js`) and the [Dynamic Language Runtime](https://github.com/IronLanguages/dlr) (`Microsoft.Scripting*.wasm`, `Microsoft.Dynamic.wasm`) | 4.0.5, branch `wasm`, the commit in `tools/ironruby.json` | Apache-2.0 | .NET Foundation and Contributors | `LICENSE-ironruby-dlr.txt` |
| IronRuby's standard library (`stdlib.zip`: Ruby's libraries and bundled gems) | as in that commit | Ruby license or BSD-2-Clause (some gems: their own, as in their files) | Yukihiro Matsumoto and the authors | `LICENSE-ruby.txt` |
| [.NET](https://github.com/dotnet/runtime) runtime and class libraries for browser-wasm (`dotnet*.js`, `dotnet.native.wasm`, `System*.wasm`, ...) | 10.0.13 | MIT | .NET Foundation and Contributors | `LICENSE-dotnet.txt` |
| [Prism](https://github.com/ruby/prism), compiled into `dotnet.native.wasm` | as in that commit | MIT | 2022-present Shopify Inc. | `LICENSE-prism.md` |
| [AngleSharp](https://github.com/AngleSharp/AngleSharp) (`AngleSharp*.wasm`, behind IronRuby's Nokogiri) | 1.5.0 (AngleSharp.Xml 1.2.0) | MIT | AngleSharp | `LICENSE-anglesharp.txt` |
| [ZstdSharp](https://github.com/oleg-st/ZstdSharp) (`ZstdSharp.wasm`, behind IronRuby's zstd-ruby), a C# port of [zstd](https://github.com/facebook/zstd) 1.5.7 | 0.8.8 | MIT (zstd: BSD-3-Clause) | Oleg Stepanischev; zstd: Meta Platforms, Inc. and affiliates | `LICENSE-zstdsharp.txt` |
| [QRCoder](https://github.com/codebude/QRCoder) (`nuget/QRCoder.dll`, `lib/net6.0`) | 1.6.0 | MIT | Raffael Herrmann, Shane Krueger | `LICENSE-qrcoder.txt` |
| [Markdig](https://github.com/xoofx/markdig) (`nuget/Markdig.dll`, `lib/net8.0`) | 0.44.0 | BSD-2-Clause | Alexandre Mutel | `LICENSE-markdig.txt` |

## The TruffleRuby lesson (`html/assets/truffleruby/`, put there on deploy)

Lesson `truffleruby` only, loaded only when it opens. Not in git:
`tools/vendor_truffleruby.rb` fetches what `tools/truffleruby.json` pins,
builds the disk image `truffleruby-<sha>.erofs` and puts it with unkernel
into place, with `NOTICE.md` and the license texts in
`html/assets/truffleruby/licenses/`, served next to the files. The Debian
packages' copyright files are in the image, next to the libraries
(`/tr/glibc/*.copyright` in the guest).

| Component | Version | License | Copyright | License text |
|---|---|---|---|---|
| [unkernel](https://github.com/pithings/unkernel): the Linux kernel compiled to WebAssembly with the aarch64 emulator kwemu (`unkernel-<version>/unkernel.wasm`) and its JavaScript SDK (`*.mjs`) | the npm package version in `tools/truffleruby.json` | kernel GPL-2.0 (source: the repository at that version), SDK MIT | the Linux kernel's authors; pithings | `unkernel-LICENSE`, `unkernel-LICENSE-MIT`, `unkernel-THIRD-PARTY.md` |
| [TruffleRuby](https://github.com/truffleruby/truffleruby) community, native standalone for linux-aarch64 (in the image) | 40.1.1 | EPL-2.0 OR GPL-2.0 OR LGPL-2.1; GraalVM Community Edition parts as in its files | Oracle and/or its affiliates; TruffleRuby contributors | `truffleruby-LICENCE.md`, `truffleruby-3rd_party_licenses.txt`, `truffleruby-GRAALVM_CE_*` |
| [CRuby](https://github.com/ruby/ruby) 4.0 for linux/arm64 (`cruby-<sha>.erofs`, mounted at `/usr/local`: `/usr/local` of the official Docker image `ruby:4.0-slim`, the digest in `tools/truffleruby.json`), for the lesson's CRuby-vs-TruffleRuby race | 4.0.10 | Ruby license or BSD-2-Clause (bundled gems: their own, as in their files) | Yukihiro Matsumoto and the Ruby contributors | the gems' license files in the image; Ruby's: https://www.ruby-lang.org/en/about/license.txt |
| libz, libgmp, libcrypt, libyaml, libffi, libssl/libcrypto from Debian 13 arm64 (in the CRuby image, `deps/`) | as in that Docker image | Zlib; LGPL-3+ or GPL-2+ (GMP); LGPL-2.1+ (libxcrypt); MIT (libyaml, libffi); Apache-2.0 (OpenSSL) | their authors | the packages' `copyright` files in `deps/` |
| glibc (libc6, libc-bin's C.utf8 locale), libgcc-s1, zlib1g from Debian 13 arm64 (in the image, `/glibc`) | as pinned in `tools/truffleruby.json` | LGPL-2.1+ (glibc), GPL-3+ with the GCC runtime exception (libgcc), Zlib | the Free Software Foundation and the authors; Jean-loup Gailly and Mark Adler | the packages' `copyright` files in the image; sources at [snapshot.debian.org](https://snapshot.debian.org/) |

## Cached gems (`html/gems/cache/`)

Gem archives the in-browser installer unpacks. They are the archives as
published on rubygems.org - `bigdecimal-pure`, `nokogiri` (nokogiri-pure) and
`ruby_pptx` are built from their own repositories by
`tools/build_gem_cache.rb`. Each archive carries its license file unless
noted.

| Gem | Version | License | Authors (per gemspec) | License file in the archive |
|---|---|---|---|---|
| actionpack | 8.1.4 | MIT | David Heinemeier Hansson | MIT-LICENSE |
| actionview | 8.1.4 | MIT | David Heinemeier Hansson | MIT-LICENSE |
| activemodel | 8.1.4 | MIT | David Heinemeier Hansson | MIT-LICENSE |
| activerecord | 8.1.4 | MIT | David Heinemeier Hansson | MIT-LICENSE |
| activesupport | 8.1.4 | MIT | David Heinemeier Hansson | MIT-LICENSE |
| base64 | 0.3.0 | Ruby, BSD-2-Clause | Yusuke Endoh | COPYING, LEGAL |
| benchmark | 0.5.0 | Ruby, BSD-2-Clause | Yukihiro Matsumoto | COPYING |
| bigdecimal-pure | 0.1.0 | MIT | Andi Idogawa | LICENSE |
| builder | 3.3.0 | MIT | Jim Weirich, Aaron Patterson | MIT-LICENSE |
| chunky_bacon | 0.1.0 | MIT; the fox drawing CC BY-SA 4.0 | Andi Idogawa | LICENSE, LICENSE-ASSETS |
| chunky_png | 1.4.0 | MIT | Willem van Bergen | LICENSE |
| cmdparse | 3.0.7 | MIT | Thomas Leitner | COPYING |
| concurrent-ruby | 1.3.8 | MIT | Jerry D'Antonio, Petr Chalupa, the Ruby Concurrency Team | LICENSE.txt |
| connection_pool | 3.0.2 | MIT | Mike Perham, Damian Janowski | LICENSE |
| crass | 1.0.8 | MIT | Ryan Grove | LICENSE |
| csv | 3.3.6 | Ruby, BSD-2-Clause | James Edward Gray II, Kouhei Sutou | LICENSE.txt |
| daru | 0.3 | BSD-2-Clause | Sameer Deshmukh | LICENSE |
| distribution | 0.8.0 | BSD-3-Clause (gemspec declares none) | Claudio Bustos, Carlos Agarie | LICENCE.md |
| drb | 2.2.3 | Ruby, BSD-2-Clause | Masatoshi SEKI | LICENSE.txt |
| erubi | 1.13.1 | MIT | Jeremy Evans, kuwata-lab.com | MIT-LICENSE |
| faker | 3.8.0 | MIT | Benjamin Curtis, Vitor Oliveira | License.txt |
| gammo | 0.3.0 | MIT | namusyaka | LICENSE.txt |
| geom2d | 0.4.1 | MIT | Thomas Leitner | LICENSE |
| herb | 0.10.3 | MIT | Marco Roth | LICENSE.txt |
| hexapdf | 1.11.0 | AGPL-3.0 (or a commercial licence from its author) | Thomas Leitner | LICENSE, agpl-3.0.txt; data/hexapdf/cmap/LICENSE.txt for its CMap data |
| i18n | 1.15.2 | MIT | Sven Fuchs, Joshua Harvey, Matt Aimonetti and others | MIT-LICENSE |
| integration | 0.1.4 | MIT (gemspec: "See README.md.") | Claudio Bustos, Ben Gimpert | README.md, its License section |
| jsg | 0.2.1 | MIT | Andi Idogawa | LICENSE.txt |
| lacci | 0.5.0 | MIT | Marco Concetto Rudilosso, Noah Gibbs | none - see below |
| logger | 1.7.0 | Ruby, BSD-2-Clause | Naotoshi Seo, SHIBATA Hiroshi | COPYING |
| loofah | 2.25.2 | MIT | Mike Dalessio, Bryan Helmkamp | MIT-LICENSE.txt |
| matrix | 0.4.3 | Ruby, BSD-2-Clause | Marc-Andre Lafortune | COPYING |
| minimization | 0.2.5 | BSD-2-Clause (gemspec declares none) | Claudio Bustos, Rajat Kapoor | LICENSE.txt |
| minitest | 5.27.0 | MIT | Ryan Davis | none - see below |
| mustermann | 4.0.0 | MIT | Konstantin Haase and others | LICENSE |
| networkx | 0.4.0 | MIT | Athitya Kumar | LICENSE.md |
| nokogiri (nokogiri-pure) | 1.19.4 | MIT | Andi Idogawa; Nokogiri: Mike Dalessio, Aaron Patterson and others | LICENSE-nokogiri.md, LICENSE-DEPENDENCIES.md (the ported libxml2, libxslt and gumbo) |
| ostruct | 0.6.3 | Ruby, BSD-2-Clause | Marc-Andre Lafortune | COPYING, BSDL |
| packable | 1.3.18 | MIT (gemspec declares none) | Marc-André Lafortune | LICENSE.txt |
| pastel | 0.8.0 | MIT | Piotr Murach | LICENSE.txt |
| pdf-core | 0.10.0 | Prawn's Ruby-style licence, GPL-2.0 or GPL-3.0, at your choice | Alexander Mankuta, Gregory Brown, Brad Ediger and others | LICENSE, COPYING, GPLv2, GPLv3 |
| prawn | 2.5.0 | Prawn's Ruby-style licence, GPL-2.0 or GPL-3.0, at your choice | Alexander Mankuta, Gregory Brown, Brad Ediger and others | LICENSE, COPYING, GPLv2, GPLv3 |
| prime | 0.1.4 | Ruby, BSD-2-Clause | Marc-Andre Lafortune | COPYING, BSDL |
| pure_jpeg | 0.4.0 | MIT | Peter Cooper | LICENSE |
| qr-bills | 2.0.0 | BSD-3-Clause; Liberation Sans in `web/assets/fonts/` SIL OFL 1.1 | Damiano Radice | none - see below |
| qr_reader | 0.0.3 | MIT | Andi Idogawa | LICENSE.txt, NOTICE |
| racc | 1.8.1 | Ruby, BSD-2-Clause | Minero Aoki, Aaron Patterson | COPYING |
| rack | 3.2.7 | MIT | Leah Neukirchen | MIT-LICENSE |
| rack-protection | 4.2.1 | MIT | Sinatra contributors | License |
| rack-session | 2.1.2 | MIT | Samuel Williams, Jeremy Evans and others | license.md |
| rack-test | 2.3.0 | MIT | Jeremy Evans, Bryan Helmkamp | MIT-LICENSE.txt |
| rackup | 2.3.1 | MIT | Samuel Williams, James Tucker, Leah Neukirchen, Jeremy Evans and others | license.md |
| rails | 8.1.4 | MIT | David Heinemeier Hansson | MIT-LICENSE |
| rails-dom-testing | 2.3.0 | MIT | Rafael Mendonça França, Kasper Timm Hansen | MIT-LICENSE |
| rails-html-sanitizer | 1.7.1 | MIT | Rafael Mendonça França, Kasper Timm Hansen, Mike Dalessio | MIT-LICENSE |
| railties | 8.1.4 | MIT | David Heinemeier Hansson | MIT-LICENSE |
| rake | 13.4.2 | MIT | Hiroshi SHIBATA, Eric Hodel, Jim Weirich | MIT-LICENSE |
| rb_heap | 1.1.0 | MIT | Florian Hartmann | LICENSE.txt |
| rexml | 3.4.4 | BSD-2-Clause | Kouhei Sutou | LICENSE.txt |
| roda | 3.108.0 | MIT | Jeremy Evans | MIT-LICENSE |
| rqrcode | 2.2.0 | MIT | Duncan Robertson | LICENSE.txt |
| rqrcode_core | 1.2.0 | MIT | Duncan Robertson | LICENSE.txt |
| ruby_pptx | 0.2.0 | MIT | Andi Idogawa | LICENSE, NOTICE |
| rubyvis | 0.7.0 | BSD-2-Clause (gemspec declares none) | Claudio Bustos | LICENSE.txt |
| rumale-core | 2.2.0 | BSD-3-Clause | yoshoku | LICENSE.txt |
| rumale-nearest_neighbors | 2.2.0 | BSD-3-Clause | yoshoku | LICENSE.txt |
| rubyzip | 3.7.0 | BSD-2-Clause | Robert Haines, John Lees-Miller, Alexander Simonov | LICENSE.md |
| scarpe-components | 0.5.0 | MIT | Marco Concetto Rudilosso, Noah Gibbs | none - see below |
| sequel | 5.109.0 | MIT | Sharon Rosner, Jeremy Evans and contributors | MIT-LICENSE |
| sinatra | 4.2.1 | MIT | Blake Mizerany, Ryan Tomayko, Simon Rozet, Konstantin Haase | LICENSE |
| strings | 0.2.1 | MIT | Piotr Murach | LICENSE.txt |
| strings-ansi | 0.2.0 | MIT | Piotr Murach | LICENSE.txt |
| swiss_qr | 0.1.0 | MIT | Andi Idogawa | LICENSE.txt |
| text-table | 1.2.4 | MIT | Aaron Tinio | LICENSE |
| thor | 1.5.0 | MIT | Yehuda Katz, José Valim | LICENSE.md |
| three-rb | 0.2.1 | MIT | LEF | LICENSE |
| tilt | 2.9.0 | MIT | Ryan Tomayko, Magnus Holm, Jeremy Evans | COPYING |
| ttfunk | 1.8.0 | Prawn's Ruby-style licence, GPL-2.0 or GPL-3.0, at your choice | Alexander Mankuta, Gregory Brown, Brad Ediger, Cameron Dutro and others | LICENSE, COPYING, GPLv2, GPLv3 |
| tty-box | 0.7.0 | MIT | Piotr Murach | LICENSE.txt |
| tty-color | 0.6.0 | MIT | Piotr Murach | LICENSE.txt |
| tty-cursor | 0.7.1 | MIT | Piotr Murach | LICENSE.txt |
| tty-font | 0.5.0 | MIT | Piotr Murach | LICENSE.txt |
| tty-screen | 0.8.2 | MIT | Piotr Murach | LICENSE.txt |
| tty-table | 0.12.0 | MIT | Piotr Murach | LICENSE.txt |
| tty-tree | 0.4.0 | MIT | Piotr Murach | LICENSE.txt |
| tzinfo | 2.0.6 | MIT | Philip Ross | LICENSE |
| tzinfo-data | 1.2026.5 | MIT | Philip Ross | LICENSE |
| unicode-display_width | 2.6.0 | MIT | Jan Lelis | MIT-LICENSE.txt |
| unicode_utils | 1.4.0 | BSD-2-Clause (gemspec declares none) | Stefan Lang | LICENSE.txt |
| useragent | 0.16.11 | MIT | Joshua Peek, Garry Shutler | LICENSE |
| wavefile | 1.1.2 | MIT | Joel Strait | LICENSE |
| zeitwerk | 2.8.3 | MIT | Xavier Noria | MIT-LICENSE |

`tools/build_gem_cache.rb` rewrites this cache; update the table with it.

**HexaPDF** is served unmodified, as published on rubygems.org; the archive
is its complete source, with the AGPL text. The PDF lesson tells learners
what the AGPL means for programs of their own that use HexaPDF.

### Gems published without a license file

Their published archives contain no license file; their gemspecs declare MIT.
The copyright lines are from the upstream projects:

- **lacci**, **scarpe-components**: Copyright (c) 2022-present, Scarpe team
  and contributors (https://github.com/scarpe-team/scarpe, LICENSE.txt).
- **minitest**: Copyright (c) Ryan Davis, seattle.rb
  (https://github.com/minitest/minitest, README).

They are provided under the MIT License:

```
Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

**qr-bills** (https://github.com/damoiser/qr-bills) declares BSD-3-Clause
and its archive has no license file; this is its repository's LICENSE. The
Liberation Sans font files it carries (`web/assets/fonts/`, unused by the
lesson) are Copyright (c) 2012 Red Hat, Inc., digitized data Copyright (c)
2010 Google Corporation, under the SIL Open Font License 1.1, as their name
tables say.

```
BSD 3-Clause License

Copyright (c) 2021, Damiano Radice (damoiser), dam.radice@gmail.com
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this
   list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.

3. Neither the name of the copyright holder nor the names of its
   contributors may be used to endorse or promote products derived from
   this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

Rumale's gems depend on numo-narray-alt, which is C and not cached:
`html/numo_narray.rb` is the course's own stand-in for it (MIT, like the
rest of the code), written against numo-narray-alt's documented behaviour.

The processing gem (https://github.com/xord/processing) draws through rays
and reflexion (C++, OpenGL) and is not cached: `html/processing.rb` is the
course's stand-in for it. Its constants, the table of colour names,
`Vector` and the maths helpers (`curvePoint`, `bezierPoint`,
`randomGaussian` …) are adapted from the gem's source, Copyright (c) 2019
xord.org, under the MIT License (the text above).

## The Pico lessons (`html/pico_sim/`, `html/pico/lib/`)

| Component | Version | License | Copyright | Files |
|---|---|---|---|---|
| [Funicular](https://github.com/picoruby/funicular)'s runtime (`picoruby-funicular`, `mrblib/`) | commit 86bb29b (the submodule of PicoRuby 4.0.3) | MIT | 2025 HASUMI Hitoshi | `html/funicular/vendor/`: the 26 `mrblib/*.rb` files - unchanged copies; sizes and SHA-256 in `vendor/VENDOR.txt` (`tools/vendor_funicular.rb`). The same code is compiled into `picoruby.wasm`; these copies let CRuby run lesson `funicular`'s apps headless |
| PicoRuby's peripheral mrblib: `picoruby-gpio`, `-pwm`, `-adc`, `-i2c`, `-spi`, `-cyw43`, `-net-http`, `-pio` (`mrbgems/<gem>/mrblib/`) | 4.0.3 (tag) | MIT (the text in `html/assets/picoruby/NOTICE.md`) | HASUMI Hitoshi and the PicoRuby contributors | `html/pico_sim/vendor/`: `gpio.rb`, `pwm.rb`, `adc.rb`, `i2c.rb`, `spi.rb`, `cyw43.rb`, `net-http/http_request.rb`, `net-http/http_response.rb`, `net-http/http_client.rb`, `pio.rb`, `pio_state_machine.rb` - unchanged copies; sizes and SHA-256 in `vendor/VENDOR.txt` (`tools/vendor_picoruby_mrblib.rb`) |
| [picoruby-ws2812](https://github.com/ksbmyk/picoruby-ws2812) (community gem, a pure-Ruby WS2812 driver over `picoruby-pio`), `mrblib/ws2812.rb` | commit 6f0b6d2 (2026-03-28) | MIT | 2025 ksbmyk | `html/pico/lib/ws2812.rb` - an unchanged copy (SHA-256 checked by `test/pico_sim_test.rb`); shown read-only as a tab in lesson `pico-robot` |
| PicoRuby's `picoruby-picomodem` device side, `mrbgems/picoruby-picomodem/mrblib/picomodem.rb` (R2P2's PicoModem / RBTP) | 4.0.3 (tag) | MIT (the text in `html/assets/picoruby/NOTICE.md`) | HASUMI Hitoshi and the PicoRuby contributors | `test/vendor/picomodem.rb` - an unchanged copy (SHA-256 checked by `test/pico_real_test.mjs`), run under CRuby by `test/pico_real_device.rb` to test `html/pico_real.js` against it; not served |
| The 5×7 font, derived from X11 misc-fixed `5x7.bdf` | - | public domain ("Public domain font. Share and enjoy.") | - | `html/pico/lib/font5x7.rb` (`tools/build_font5x7.rb`) |

`html/pico_real.js` (a real Pico over Web Serial and Web Bluetooth) is our
own code; it follows R2P2's protocol as PicoRuby 4.0.3's sources and the R2P2
Web Terminal (picoruby.org, `pages/r2p2/terminal.rb`) implement it, and copies
no code from them.

The rest of the simulator (`prims.rb`, the devices and stand-ins) is our own
code, written from the PicoRuby 4.0.3 C sources' behaviour and the parts'
datasheets (Bosch BME280, Solomon Systech SSD16xx/UC8151, Toshiba TB6612,
Sitronix ST7789V, Worldsemi WS2812B, the RP2040/RP2350 PIO chapters).
The drivers in `html/pico/lib/{de,en,ja}/` are our own; the e-paper's command
sequence and the PicoGo's pins and motor direction table follow Waveshare's
MicroPython/C demo code (`EPD_2in13_V4`, `Motor.py`, `Pico-LCD-1.14.py`,
`Pico-RGB-LED.py`) as facts - no code was copied. The board, breadboard and part drawings in `html/pico_board.js` and
`html/assets/pico/prremote-sequence.svg` are our own. "Raspberry Pi" and
"Pico" are trademarks of Raspberry Pi Ltd, "Waveshare" and "PicoGo" of
Waveshare Electronics; they are named to identify the hardware only.

## Data

| Data | License | Source | Files |
|---|---|---|---|
| USGS "All Earthquakes, Past Month" (the snapshot of 2026-10-17: 10,224 earthquakes; and its 622 of magnitude 4.5 or more) | Public domain (U.S. Government work) | U.S. Geological Survey, Earthquake Hazards Program, https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/all_month.geojson | `tools/jruby-data/` (unchanged; `4.5_month.geojson` filtered from it), served from `html/assets/jruby/data/` (lesson `jruby`); `SOURCE.txt` |
| Weather in Zurich, one answer of the Open-Meteo forecast API (fetched 2026-10-17), the Pico lessons' canned fallback | CC BY 4.0 | Weather data by [Open-Meteo.com](https://open-meteo.com/) | `html/assets/data/pico/http/api.open-meteo.com__*.json` |
| The gem `rake`'s entry in the rubygems.org API (fetched 2026-10-17), the same | facts about a gem (its own metadata) | https://rubygems.org/api/v1/gems/rake.json | `html/assets/data/pico/http/rubygems.org__*.json` |
| The camera's two pictures | our own (procedural drawings, `tools/make_pico_fixtures.rb`) | - | `html/assets/data/pico/camera/{chunky,bacon}.pgm` |
| Optical Recognition of Handwritten Digits (the 1797 digits of its test part, as scikit-learn ships them) | CC BY 4.0 | E. Alpaydin, C. Kaynak, UCI Machine Learning Repository, https://archive.ics.uci.edu/dataset/80/optical+recognition+of+handwritten+digits | `html/assets/data/digits.csv` (unchanged values, integers instead of floats) |

## Not bundled

Gems installed at runtime from rubygems.org, and pages fetched through the
same-origin bridges (`nginx/default.conf`), go straight from their source to the
learner's browser; the site only relays and caches them.

## The 📦 Program button (optional, `html/compile/`)

The toolchain that turns a cell into a Windows or Linux program is built by
`tools/compile/build.sh` into `html/compile/toolchain/` and is not part of the
repository; a deployment that builds it ships these:

| Component | Version | License | Where |
|---|---|---|---|
| [Spinel](https://github.com/matz/spinel) (compiler as wasm, runtime archives and headers inside every program) | master 84f5b50 | MIT | `toolchain/spinel.wasm`, `toolchain/pkg/` |
| [LLVM](https://llvm.org/) clang and lld as wasm | 20.1.2 | Apache-2.0 WITH LLVM-exception | `toolchain/clang.*`, `toolchain/lld.*` |
| [llvm-mingw](https://github.com/mstorsjo/llvm-mingw) / [mingw-w64](https://www.mingw-w64.org/) headers and libraries (linked into every `.exe`) | 20261006 | ZPL-2.1 and public domain (headers, import libraries), BSD/MIT parts | `toolchain/pkg/win.tar.gz` |
| [musl libc](https://musl.libc.org/) (linked statically into every Linux program) | Alpine's | MIT | `toolchain/pkg/linux.tar.gz` |
| libgcc, libgcc_eh (Alpine's gcc) | Alpine's | GPL-3.0 WITH GCC-exception | `toolchain/pkg/linux.tar.gz` |
| [wasi-sdk](https://github.com/WebAssembly/wasi-sdk) (builds Spinel's wasm) | 34 | Apache-2.0 WITH LLVM-exception, wasi-libc MIT/BSD | not shipped |
| [@bjorn3/browser_wasi_shim](https://github.com/bjorn3/browser_wasi_shim) | 0.4.2 | MIT OR Apache-2.0 | `html/compile/wasi-shim/` (licenses beside it) |
