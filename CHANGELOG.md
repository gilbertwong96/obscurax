# Changelog

## Unreleased

## 0.3.4 - 2026-12-31

### Changed

- Upgraded the bundled browser engine to obscura v0.3.0 (144 upstream commits). `@font-face` rules in linked stylesheets now load, `FontFace.load()` settles and font set events fire, so a webfont a linked stylesheet declares is no longer skipped. Frame scripts and resources resolve against the document's base URL, deferred external classic scripts in a frame run before its `DOMContentLoaded`, and a fixed-position element keeps its viewport-relative offset while the page scrolls. `element.assignedSlot` reports the assigned slot, and `navigator.mimeTypes[i].enabledPlugin` reports the owning plugin where it used to be `null`.
- CDP's `Page.navigate` now defaults its `waitUntil` to `domcontentloaded` instead of `load`, so a client gets its reply before the load event. `Obscurax.Page.goto/3` does not use that path — it calls `Page::navigate_with_wait(WaitUntil::Load)` — so it still returns after load.

### Compatibility

- obscura v0.3.0's Android phone emulation — a 412 × 839 viewport, device scale 2.625, touch input and a new `Android` identity — is not bound: `:stealth_platform` still accepts `:windows`, `:macos`, `:linux` and `:host`, because an identity-only Android would claim a phone on a desktop viewport with no touch points. A `:user_agent` that names Android does switch `navigator.platform` and the client-hint platform to that identity, so the UA alone no longer leaves the platform at its default.

## 0.3.3 - 2026-12-11

### Added

- `Obscurax.Browser.new/1` takes `:stealth_platform` — `:windows`, `:macos`, `:linux`, or `:host` for the machine the NIF was built for — and makes the page report that OS family through `navigator.platform`, the client-hint platform and, unless `:user_agent` is given, the User-Agent. It changes the identity a page sees, not how requests are sent. `:host` follows the release target when the NIF is precompiled.

### Changed

- Upgraded the bundled browser engine to obscura v0.2.9 (135 upstream commits). `postMessage` with an omitted `targetOrigin` now reaches only a same-origin receiver, so a cross-origin `iframe.contentWindow.postMessage(data)` that used to arrive is dropped; the frame has to name the origin. `settle/2` commits a document navigation a timer queues while it pumps the event loop, where it used to return with the navigation still pending, so a page that reloads itself from `setTimeout` ends up on the URL it navigated to. `querySelector(":focus")` — and `wait_for_selector/3` with it — matches the focused element, `HTMLSelectElement.selectedOptions` reports the current selection, and XHR decodes `responseText` with the response charset rather than assuming UTF-8.
- The cookie jar is bounded. A cookie whose name and value exceed 4096 bytes, or whose `Domain`/`Path` attribute exceeds 1024, is dropped instead of stored; a domain keeps at most 180 cookies and the jar at most 3300, shedding the oldest first. `Obscurax.CookieStore.get_all/1` therefore stops growing with a page that writes cookies in a loop.

### Fixed

- A proxy URL the engine cannot parse is rejected by `Obscurax.Browser.new/1` with `{:error, %Obscurax.Error{kind: :invalid_proxy}}`, and `new!/1` raises it, instead of the URL being dropped and the request going out unmasked.

## 0.3.2 - 2026-12-04

### Changed

- Upgraded the bundled browser engine to obscura v0.2.8 (147 upstream commits). Canvas2D composites in straight-alpha RGBA like Chromium, so `getImageData` now returns `[255,0,0,128]` where a half-alpha fill used to give `[128,0,0,64]`. Classic scripts in a child frame keep their owning document's execution state, including `currentScript` and `document.write()`, and the navigation deadline now also bounds blocking inline-script execution instead of letting a page hang past it.
- Stealth mode sends client hints that match an overridden user agent, while an explicitly supplied header still wins. Whether this changes how sites detect the engine has not been verified.

### Notes

- The upstream WebGL 1 preview is a separate Linux x86-64 archive: it needs the `native-webgl` build feature and `OBSCURA_WEBGL_ENABLE=1`. These precompiled NIFs do not enable it, so `canvas.getContext("webgl")` keeps returning `nil`.
- The `lru` and `quinn-proto` advisories upstream patched do not reach this crate: `lru` is absent from the lockfile, and `quinn-proto` is an optional HTTP/3 dependency of `reqwest` that neither obscura nor this crate enables.

## 0.3.1 - 2026-11-16

### Changed

- Upgraded the bundled browser engine to obscura v0.2.7 (87 upstream commits). Back and Forward traverse a live document without reloading it or duplicating history entries, forms, selects, and tables expose the live collections automation expects, custom elements receive their connection and observed-attribute reactions, and 24 more HTML interfaces get distinct prototypes instead of aliasing unrelated tags. Grid track redistribution, invalid grid spans, malformed CSS imports, short SVG `viewBox` values, and deeply nested documents no longer hang or abort the process.
- Navigation now fails with `{:error, %Obscurax.Error{kind: :navigation}}` when the response is an empty HTTP error, instead of reporting success for a blank page. A noninteractive `confirm()` returns `false` instead of accepting the action; `alert()` and `prompt()` are unchanged.

### Security

- Browsers created with `:storage_dir` write owner-only profiles: `0700` directories and a `0600` cookie file on Unix, with existing directory permissions left alone. Engine hardening carried in v0.2.7 also scopes imported public-suffix cookies to their exact host, keeps the privileged `deno_core` bootstrap alias out of page globals, and validates history URLs against the committed document URL.

## 0.3.0 - 2026-11-04

### Breaking changes

- `Obscurax.Page`'s `enable_interception/1` is replaced by `enable_interception/2`, which takes a handler and returns `{:ok, pid}`. obscura v0.2.6 intercepts the main document request, so every navigation now waits on a reply; answering from the process that awaits `goto/3` deadlocked until the 30s reply deadline continued the request. The handler runs in its own process, so the caller can navigate. `stop_interception/1` turns interception off.

### Added

- The main document request can be fulfilled, rewritten, or blocked. Fulfilling it replaces the whole page without a network round trip; failing it makes `goto/3` return `{:error, %Obscurax.Error{kind: :navigation}}`.

### Changed

- Upgraded the bundled browser engine to obscura v0.2.6 (117 upstream commits). Intercepted navigations keep their supplied bytes, repeated `Set-Cookie` headers, and request-local method and header overrides; CDP stays responsive while an evaluation awaits a promise; explicit network-idle navigation honours its deadline instead of reporting a false idle after five seconds; `checkVisibility()` and the computed-style longhands report what the engine actually laid out.

### Fixed

- `allow_file_access` reaches the HTTP client that enforces it. obscura v0.2.6 moved the `file://` gate into the loader, so setting the context field alone left every fetch refused.

## 0.2.1 - 2026-10-20

### Added

- `Obscurax.Page.evaluate_script/2` and `evaluate_script!/2` run a script, await a returned promise, and return `{:error, %Obscurax.Error{kind: :js_eval}}` when JavaScript throws or rejects. A promise that never settles fails after 30s instead of wedging the page thread.
- `Obscurax.Page.content_type/1` returns the document MIME type.
- `Obscurax.Page.stop_loading/1` cancels the document load in flight.
- Interception messages carry `headers`: the headers the page set on the request itself, such as `fetch(url, {headers: ...})`.

### Changed

- Upgraded the bundled browser engine to obscura v0.2.5 (128 upstream commits). Web Storage and IndexedDB are now owned by the browser context, so `localStorage` survives navigation and is shared by the pages of one browser; each page's isolated context copy now shares those stores instead of starting empty. IndexedDB transactions commit atomically or roll back, module and stealth request histories keep their response bodies, and colour-scheme emulation reaches `matchMedia()` and rendering.

## 0.2.0 - 2026-10-16

### Breaking changes

- `file://` navigation is disabled unless a browser opts in with `:allow_file_access`. obscura v0.2.4 moved this gate from the CLI to the browser context, where it defaults to disabled, so without the new option `goto/2` returns `{:error, %Obscurax.Error{kind: :navigation}}` for those URLs and the page stays on `about:blank`.

### Added

- `:allow_file_access` option for `Obscurax.Browser.new/1`, which permits `file://` navigation for local HTML testing. A page can never navigate itself from a web origin into `file://`, regardless of this option.

### Changed

- Upgraded the bundled browser engine to obscura v0.2.4 (212 upstream commits). Iframe teardown can no longer abort the process during garbage collection, input and page-lifecycle behaviour tracks browsers more closely, and automation waits less on idle polling and CDP replies.

### Fixed

- `Obscurax.Browser.new/1` options are now actually applied. The NIF looked them up under binary map keys while the Elixir side sent atoms, so `:stealth`, `:proxy`, `:user_agent`, and `:storage_dir` were silently ignored. Custom user agents and proxies now take effect, and `:storage_dir` now loads and saves cookies.

### Security

- Engine hardening carried in obscura v0.2.4: malformed request-interception rewrites and Teredo addresses are rejected by the SSRF gate, `history.pushState()` and `replaceState()` enforce same-origin URLs, and `__Host-` cookies, cookie expiry parsing, and IP-domain matching were tightened.

## 0.1.1 - 2026-09-28

### Changed

- Creating a browser no longer blocks a BEAM scheduler.

### Fixed

- Concurrent page navigation could fail intermittently with `error sending request for url` when one page was closed while sibling pages were still navigating (`dispatch task is gone <- runtime dropped the dispatch task`). Each page now has its own HTTP connection pool, so a page's runtime only owns its own connections.
- `goto/2` error messages no longer repeat the `navigation error:` prefix.

## v0.1.0 (2026-07-19)

Initial release.

### Added

- **Browser API** — `Obscurax.Browser.new/1`, `new_page/1`, `cookies/1` with stealth mode support
- **Page API** — navigation (`goto/2`, `url/1`), V8 JavaScript evaluation (`evaluate/2`), DOM content (`content/1`), element operations (`query_selector/2`, `wait_for_selector/3`, `element_text/2`, `element_attribute/3`, `element_click/2`), preload scripts (`add_preload_script/2`), and page settle (`settle/2`)
- **Passive observers** — `on_request/2` and `on_response/2` fire messages into a callback GenServer for every network event
- **Request interception** — `enable_interception/1` and `reply_intercept/3` to pause, inspect, modify, mock, or block requests
- **CookieStore** — full cookie CRUD (`set/3`, `get_all/1`, `get_for_url/2`, `save/2`, `load/2`)
- **Structured errors** — `Obscurax.Error` exception with `kind`, `message`, and `context` struct typed by error kind
- **Bang variants** — all public functions have `!` variants that raise `Obscurax.Error`
- **Per-page OS thread** — each page runs on a dedicated OS thread with its own tokio `current_thread` runtime and V8 isolate for true parallelism
- **Dirty CPU schedulers** — V8 evaluation runs on dirty CPU NIFs so it never blocks the BEAM
- **Precompiled NIF distribution** — `rustler_precompiled` downloads prebuilt binaries at compile time; no Rust toolchain required for end users
- **Callback GenServer** — `Obscurax.Callback` wraps user functions with fault tolerance (survives raises)

### Build & CI

- Rustler 0.38 + obscura (deno_core 0.408, v8 149.4.0)
- NIF 2.17 only (Elixir 1.18+ / OTP 26+)
- 4 precompiled targets: `aarch64-apple-darwin`, `aarch64-unknown-linux-gnu`, `x86_64-unknown-linux-gnu`, `x86_64-pc-windows-msvc`
- CI on ubuntu-24.04/OTP 29 and macos-14/OTP 27
- `mix ci` alias: compile, format check, credo --strict, deps audit, xref graph, dialyzer, ex_dna, reach dead-code/smells, test --cover (80% threshold)
- `cargo fmt --check` + `cargo clippy -- -D warnings` enforced

### Known Limitations

- Tests hit real network (`https://example.com`) — no local test server
- `goto/2` timeout leaks messages — no cancellation mechanism yet
- `browser_new_page` returns `Ok` before V8 init completes — failures surface as `page_closed` later
- No musl/riscv64/windows-gnu support — rusty_v8 has no prebuilt binaries for these targets
- No Intel macOS (`x86_64-apple-darwin`) precompiled binary — build from source with `OBSCURAX_BUILD=true`
- Currently depends on obscura fork (`gilbertwong96/obscura@upgrade-deno-core`) — will switch to upstream once [obscura PR #445](https://github.com/h4ckf0r0day/obscura/pull/445) is merged
