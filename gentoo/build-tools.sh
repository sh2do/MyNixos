#!/usr/bin/env bash
# Build the mango desk tools from source, pinned, into ~/.local/bin, and fetch
# the bitmap font they use. Run as yourself (not root). Safe to re-run: a tool
# already built at its pinned commit is skipped.
#
#   rs-yambar   bar         https://github.com/fxmfxmfx/rs-yambar   (MIT)
#   rs-wwidget  widgets     https://github.com/fxmfxmfx/rs-wwidget  (MIT)
#   MxPlus IBM VGA 8x16     int10h.org Ultimate Oldschool PC Font Pack (CC BY-SA 4.0),
#                           MidTilde variant as bundled in fxmfxmfx/mango-dotfiles
set -euo pipefail

src=${FORGE_SRC_DIR:-$HOME/.local/src}
bin=$HOME/.local/bin
fonts=$HOME/.local/share/fonts/mxplus

# name  repo  commit
tools=(
  "rs-yambar  https://github.com/fxmfxmfx/rs-yambar   ba4015500d4fc3965ffb4e6bf07f973f43ef942e"
  "rs-wwidget https://github.com/fxmfxmfx/rs-wwidget  d7c4cc4dc3b744193c526ebc13ac3dcdd44300f4"
)

font_base=https://raw.githubusercontent.com/fxmfxmfx/mango-dotfiles/ec9ff24e8775f94d5ee681ef46b9e023e6a732b7/fonts
font_files=(
  MxPlus_IBM_VGA_8x16_MidTilde.ttf
  MxPlus_IBM_VGA_8x16_MidTilde_Bold.ttf
  MxPlus_IBM_VGA_8x16_MidTilde_Italic.ttf
  MxPlus_IBM_VGA_8x16_MidTilde_BoldItalic.ttf
)

[ "$(id -u)" -ne 0 ] || { echo "run as yourself, not root" >&2; exit 1; }
mkdir -p "$src" "$bin" "$fonts"

for line in "${tools[@]}"; do
  read -r name repo commit <<<"$line"
  dir=$src/$name
  stamp=$dir/.forge-built
  if [ -x "$bin/$name" ] && [ "$(cat "$stamp" 2>/dev/null)" = "$commit" ]; then
    echo "$name: already at ${commit:0:7}"
    continue
  fi
  [ -d "$dir/.git" ] || git clone -q "$repo" "$dir"
  git -C "$dir" fetch -q origin "$commit" 2>/dev/null || git -C "$dir" fetch -q origin
  git -C "$dir" -c advice.detachedHead=false checkout -q "$commit"
  echo "$name: building ${commit:0:7}"
  (cd "$dir" && cargo build --release --locked 2>&1 | tail -3)
  install -m 755 "$dir/target/release/$name" "$bin/$name.new"
  mv -f "$bin/$name.new" "$bin/$name"
  echo "$commit" > "$stamp"
done

for f in "${font_files[@]}"; do
  [ -s "$fonts/$f" ] || curl -fsSL --retry 3 -o "$fonts/$f" "$font_base/$f"
done
fc-cache -f "$fonts" >/dev/null
fc-list | grep 'MxPlus IBM VGA' >/dev/null && echo "font: MxPlus IBM VGA 8x16 installed"
