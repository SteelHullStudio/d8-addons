# Page bench

Opens resource pages in headless Chrome at the screen sizes players have, drives each into its states with the
messages its client script sends, and reports:

- text under 12 px (on a Steam Deck, 1280 x 800 on 7 inches, smaller text is hard to read);
- things outside the screen;
- clickable things under 32 px (hard to hit with the controller cursor);
- `:hover` rules that show something else (a controller cursor can hover, a touch screen cannot).

Pages load from `https://<resource>/` as in the game: files come from the resource folder, every other request (a NUI
callback) answers `{}`. A screenshot of every state and size goes next to `report.json`.

```bash
node --experimental-websocket tools/page-bench/bench.js --root resources --scenarios tools/page-bench/scenarios-d8.js --out /tmp/bench
```

Options: `--sizes 1280x800,1920x1080,3440x1440` (the default), `--only <scenario name prefix>`. Chrome comes from
`CHROME` (default `flatpak run com.google.Chrome`); its profile lives in Chrome's own data folder and is removed afterwards.
A scenario is `{ name, resource, page?, steps: [{ post: message } | { eval: js }, wait?], settle? }`.

`scenarios-orp.js` covers the Outpost Roleplay pages (run it with `--root <day8-outpost-roleplay>/resources/[orp]`).

The quick check that runs with the other tests is `tests/deck_pages_test.js` (font sizes and the 32 px rule in each
page's stylesheet).
