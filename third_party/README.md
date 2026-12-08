`nlohmann/json.hpp` is the unmodified single header from nlohmann/json v3.12.0:
https://github.com/nlohmann/json/blob/v3.12.0/single_include/nlohmann/json.hpp

SHA-256: `aaf127c04cb31c406e5b04a63f1ae89369fccde6d8fa7cdda1ed4f32dfc5de63`.
Its MIT license is preserved in `nlohmann/LICENSE.MIT` and in the header itself.
The header is used for the CLI JSONL protocol and result manifest. GUI parsing
uses Qt's JSON parser, allowing independently encoded protocol fixtures in tests.

## Material Color Utilities

The GUI embeds the C++ Material Color Utilities library (Apache-2.0), revision
`dd62982dfdefdfc9232ce8d76e122fb1c6d188ae`. Sources, license, archive digest and
local portability changes are retained in `third_party/material-color-utilities`.
The GUI uses it to generate Tonal Spot, Expressive, Vibrant and Neutral palettes locally.

## GUI fonts

The GUI embeds both font files as Qt resources. Their original license texts
are installed alongside the other application notices.

| File in `gui-fonts/` | Upstream | SHA-256 |
| --- | --- | --- |
| `RobotoFlex.ttf` | Unmodified variable font from the [Roboto Flex 3.200 release](https://github.com/googlefonts/roboto-flex/releases/tag/3.200), revision `739e06dc46ebb14cddd88b9768a6c1504d4677f6`. SIL OFL 1.1 in `Roboto-Flex-OFL-1.1.txt`. | `a55c1e67f6dcf27f2bb71dc3e4c03d3abcbc5054411aac943b2f94985195825e` |
| `MaterialSymbolsRounded.ttf` | Modified subset of Google's [Material Symbols Rounded](https://github.com/google/material-design-icons/tree/10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7/variablefont), revision `10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7`. Apache 2.0 in `Material-Symbols-Apache-2.0.txt`. | `7abb2ba34ce88c8b37b2c3df48c3d27e4a3721cbaaecdde92da97fdbf26c7f21` |

Roboto Flex is the variable TTF inside `roboto-flex-fonts.zip`
(SHA-256 `6b2b14e11308c7d3e8388b623cf740c46b872e7519198e0cff8062e52b75239b`).
The Material Symbols upstream file is `MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf`
(SHA-256 `7e74e36533ccee12c2b81e75bfcf3ccf123d3bb7e7e46d65d94445f23db0c97c`).
The subset retains only Subject, History, Layers and Settings and keeps the
upstream font axes. Rebuild the subset with FontTools 4.61.0 if the navigation
icons change:

```sh
fonttools subset 'MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf' \
  --unicodes=E8D2,E8B3,E53B,E8B8 --layout-features='' --name-IDs='*' \
  --no-recalc-timestamp --output-file=MaterialSymbolsRounded.ttf
```
