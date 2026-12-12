# UIManGo Runtime & MCP Server

A PC runtime that emulates the **Blockman GO** C++ UI layer, packaged as an **MCP server** so an AI
agent can run Lua UI scripts, look at the rendered interface, click/drag/scroll it, and fix its own
mistakes — without the game.

Written in **Rust**. One standalone binary. No Python, no GPU, no game install.

```
Lua script (.lua)  ──►  mlua (Lua 5.4)  ──►  widget tree  ──►  tiny-skia + ab_glyph  ──►  PNG
                                               ▲                                       │
                                               └──── ui_interact / ui_tick ◄───────────┘
```

![Runtime demo](docs/screenshots/demo.png)

## Why this exists

Editing mod UI used to mean: rebuild → install on device → launch game → screenshot → guess.
Five to ten minutes per iteration. This runtime cuts it to seconds: load `.lua` → render PNG →
look → edit → repeat.

It is not a mock-up. It runs the **real Lua files** — loads all 16 parts of a production mod menu,
builds **994 widgets**, switches tabs, drags the floating button, scrolls lists.

## Features

| Area | What works |
|---|---|
| **Coordinates** | `UDim {scale, offset}`, `SetArea/SetPosition/SetSize`, 3×3 alignment, per-node clipping |
| **Widgets** | Window, Layout, StaticText, StaticImage, Button, CheckBox, RadioButton, ProgressBar, Slider, Edit/InputBox, List, ListHorizontal, GridView, PageView, ScrollablePane |
| **Auto-layout** | `List` stacks by `SetItemHeight`, `ListHorizontal` by `SetItemWidth`, `GridView` by `InitConfig(rowSize, hSpace, vSpace)` |
| **Scrolling** | Clip + content offset, scrollbar appears on overflow, vertical and horizontal |
| **Events** | Click, ButtonClick, TouchDown/Move/Up, DragStart/Dragging/DragEnd, CheckStateChanged, RadioStateChanged, ScrollMoveStart/Change/End, LongTouch, TextChanged, EditTextInput |
| **Timers** | `LuaTimer:scheduleTimer/schedule/scheduleWithEnd/cancel/resetTimer` on a **virtual clock** — fast-forward one second in a single call |
| **Text** | Real font metrics (`GetTextWidth/GetTextHeight`), word-wrap, bordered, auto-font |
| **Images** | Loads real PNGs from `assets/`, bilinear scaling, cached; falls back to a labelled placeholder |
| **Hot reload** | Edit the `.lua` → next tool call reloads it and logs `hot-reloaded` |

## Install

Prebuilt binaries ship in this repository. Source is not distributed.

| Platform | Binary | Notes |
|---|---|---|
| Windows x64 | `bin/uimango-mcp.exe` | includes interactive `desktop` mode |
| Linux x64 | `bin/uimango-mcp-linux-x86_64` | **static musl** - runs on any distro, no glibc needed |

### One-click MCP setup

Double-click **`install-mcp.bat`**. It detects installed AI CLIs (WorkBuddy, Claude Desktop,
Claude Code, Cursor, Windsurf, Cline, Gemini CLI), lists what it found, lets you pick which ones to
configure, then writes the `uimango` entry into each config — backing up the original first.

```
  [+] 1. WorkBuddy          C:\Users\<you>\.workbuddy-ai\mcp.json
  [?] 2. Cursor             C:\Users\<you>\.cursor\mcp.json
  Type one or more numbers (e.g. 1,3)  -  or  A = all  -  or  Q = quit
```

`install-mcp.bat --list` only lists, changes nothing.

### Manual

On Linux x64, make the bundled executable runnable before configuring your MCP client. From the repository root:

```bash
chmod +x bin/uimango-mcp-linux-x86_64
```

If your MCP client uses a JSON `mcpServers` configuration, add this entry. Replace the example `command` with the absolute path to your checkout’s executable:

- **Windows x64:** `C:\uimango-runtime\bin\uimango-mcp.exe`
- **Linux x64:** `/home/you/uimango-runtime/bin/uimango-mcp-linux-x86_64`

For Windows paths in JSON, escape each backslash as shown below.

```json
{
  "mcpServers": {
    "uimango": {
      "command": "C:\\uimango-runtime\\bin\\uimango-mcp.exe",
      "args": []
    }
  }
}
```

If your client uses a different configuration format, use the same executable path and leave the arguments empty. Restart the client and approve the new server if prompted.

## Usage

```bash
# Windows
bin\uimango-mcp.exe run <your-script.lua> 1280 720 out.png

# Linux
chmod +x bin/uimango-mcp-linux-x86_64
./bin/uimango-mcp-linux-x86_64 run <your-script.lua> 1280 720 out.png
```

| Command | What it does |
|---|---|
| *(none)* | MCP server over stdio - what the agent talks to |
| `run <script> [w] [h] [out.png]` | render one frame to a PNG |
| `desktop <script> [w] [h]` | interactive window, real mouse/keyboard - **Windows only** |

## MCP tools

| Tool | Purpose |
|---|---|
| `ui_load_and_run(script_path, screen_width, screen_height)` | Reset the runtime and execute a `.lua` |
| `ui_visual_inspect(grid, boxes, scale, file_name)` | Render PNG, return **image content** + file path; `boxes=true` draws every widget's frame and name |
| `ui_get_hierarchy_and_logs(include_logs, log_limit)` | JSON widget tree (real pixel rects, visibility, text, scroll) + console log + Lua errors |
| `ui_interact(action, x, y, end_x, end_y, steps, delta, text)` | `click` `down` `move` `up` `drag` `scroll` `hold` `type` `clear` |
| `ui_tick(ms)` | Fast-forward the virtual clock (animations, typewriter, timers) |
| `ui_eval(code)` | Run Lua inside the live runtime, return the result |

## Ground truth

No decompiler involved. Three sources, in order of trust:

1. `CppLayer/Src/LuaRegister/UI/UI_Register.h` — the complete C++→Lua binding surface (~76 KB header).
2. `Media/Scripts/Engine/lua/engine_client/ui/` — the real Lua layer (`CCustomGUI`, `IGUIWindow`, `cui/*`).
3. The mod script itself — the only proof of which APIs are actually called.

Anything not backed by those three does not get written. That is why unknown methods do not crash the
runtime: it logs `API chua mo phong: <Name> (<Widget>)` and returns `nil` instead of inventing
behaviour.

## Layout model

```
x = pos.x.scale * parentW + pos.x.offset + alignFactor * (parentW - w)
```

`alignFactor` is 0 / 0.5 / 1 from `SetHorizontalAlignment`. Same on the Y axis. Scroll containers
clip their children and shift them by `-scroll_x / -scroll_y`.

## What is in this repository

```
bin/uimango-mcp.exe               Windows x64 binary
bin/uimango-mcp-linux-x86_64      Linux x64 binary (static musl)
install-mcp.bat                   detects your AI CLIs and registers the server
docs/screenshots/                 rendered output
README.md, LICENSE
```

Source code, build files and test harness are **not** part of this repository.

## Limitations

- `loadWindowFromFile` (engine JSON layouts) is not supported.
- 11 widgets have no **behaviour** yet (ActorWindow, SceneMap, Animate, Cell, TableView,
  ItemStack/Slot, BubbleContain, ScrollCard, ScrollableInventory, EffectViewOfObtainment,
  UrlImage). They still show an identifying frame in renders and in the hierarchy.
- `setMaterial`, `playAction`, `PlayEffect`, `SetVertexData` are no-ops (no shaders, no meshes).
- Linux includes [DejaVu Sans](docs/DejaVu-LICENSE.txt) for Latin and Vietnamese text, even on minimal systems without installed fonts. For Chinese, Japanese or Korean text, install Noto Sans CJK before starting the renderer. Windows uses Segoe UI and Microsoft YaHei when available.
- PNG only for assets.
- `desktop` mode is Windows-only; on Linux use `run` or the MCP server.

## License

Proprietary, **closed source**. See [LICENSE](LICENSE). Copying, redistribution or commercial use is
not permitted without written consent.
