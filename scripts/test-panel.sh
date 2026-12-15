#!/bin/zsh
# Codex • PopSelection v1.3 • run with absolute scratch directory
set -eu
cd "${0:A:h:h}"
mkdir -p "$1/panel"
sed '/^let app=NSApplication.shared/,$d' main.swift > "$1/panel/main.swift"
cat >> "$1/panel/main.swift" <<'SWIFT'
let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let d=App()
d.panel=NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
d.panel.isOpaque=false
d.panel.backgroundColor = .clear
let screen=NSScreen.main!.visibleFrame
for p in [NSPoint(x:screen.minX,y:screen.minY),NSPoint(x:screen.maxX-1,y:screen.maxY-1)] {
    d.present("structure of a peptide",at:p)
    let frame=d.panel.frame
    print("shown:",d.panel.isVisible,"frame:",frame)
    precondition(d.panel.isVisible && frame.width>30 && frame.height>30 && screen.contains(frame))
    precondition((d.panel.contentView as? NSGlassEffectView)?.contentView != nil)
    d.hide()
    precondition(!d.panel.isVisible)
}
print("Panel placement and dismissal OK")
SWIFT
swiftc Actions.swift -target arm64-apple-macos27.0 "$1/panel/main.swift" -o "$1/panel/test"
"$1/panel/test"
