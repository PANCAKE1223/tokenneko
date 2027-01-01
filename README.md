# tokenneko

**English** | [简体中文](README.zh-CN.md)

`macOS 14+` · `Apple Silicon` · [v0.3.0](https://github.com/PANCAKE1223/tokenneko/releases/tag/v0.3.0) · [MIT License](LICENSE)

[![Download for macOS](docs/download-en.svg)](https://github.com/PANCAKE1223/tokenneko/releases/download/v0.3.0/tokenneko-0.3.0-arm64.zip)

Monitor local Codex activity from a floating seven-day chart. Hover over a column or date to see the three busiest chats that day. Switch between five-hour and weekly limits, or shrink the window to a single progress bar.

<img src="docs/monster.png" width="124" alt="tokenneko">

Double-click the monster to open the chart. The yellow − returns to the pet. The red × quits the app.

![Floating chart showing synthetic data](docs/demo-en.png)

## Run

The preview targets macOS 14+ on Apple Silicon. English and Simplified Chinese are supported. Double-click the cat and select EN or 中文 in the top bar. The app remembers your choice. Reopen Details to see the new language. Extract the arm64 ZIP, move tokenneko.app to Applications and open it. The app includes its Python runtime. This build has an ad hoc signature and has not been notarized. macOS may block downloaded copies. You can build locally from reviewed source.

- Local quota snapshots are checked every 15 seconds. The app remembers five-point milestones within the five-hour window across restarts and combines missed steps into one bubble. The first reading initializes the tracker silently.
- Right-click either pet to show the five-hour balance for three seconds.
- Hover over the pet and scroll to resize it from 124 to 40 points. At the smallest size it becomes a purple cat head.
- Drag the header to move. Drag a corner to scale. Double-click the compact bar to restore the window.
- Choose 详情 to open a local dashboard. Compare cached input, fresh input and output over 1, 7 or 30 calendar days. Close the widget with × to end the local service.
- Optional AI advice requires a logged-in Codex CLI on PATH, in a standard Homebrew location or bundled with ChatGPT. Clicking 分析使用习惯 uses Codex quota.

## Data and limitations

The service reads session logs, archived sessions and the title index from CODEX_HOME (default ~/.codex). Only local logs are counted. Forks with inherited history are skipped. Large histories can slow down the 30-second refresh. Quotas are snapshots from logs and can go stale. Cached input is included in totals. Counts do not measure billing or remaining allowance.

The dashboard serves chat titles and usage on loopback with a random port and session URL. Keep that URL private. Browser history may retain it. The analysis prompt includes numeric group summaries and instructions, omitting titles, messages and paths. The optional CLI makes a network request under your account. Review screenshots before sharing. Never attach session logs to issues.

## Build and check

Install Xcode Command Line Tools and Python 3.12, then run from this directory.

```sh
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install 'pyinstaller>=6.10,<7'
python3 -m unittest discover -s tests
./build.sh
python3 tests/smoke.py
```

The app and ZIP appear in dist/. The build targets the host architecture. CI checks builds on macOS without publishing. Tests use synthetic sessions and do not call a model.

Independent community project. MIT license for the project source.
