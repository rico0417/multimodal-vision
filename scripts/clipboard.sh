#!/bin/bash
set -euo pipefail
if [ "$(uname -s)" != "Darwin" ]; then
  echo "ERROR: clipboard image read is macOS-only" >&2
  exit 1
fi
OUT="${1:-}"
if [ -z "$OUT" ]; then
  OUT="$(mktemp -d)/clipboard-$(date +%s).png"
fi
mkdir -p "$(dirname "$OUT")"
CLIPBOARD_OUT="$OUT" swift - <<'SWIFT'
import AppKit
import Foundation

let outPath = ProcessInfo.processInfo.environment["CLIPBOARD_OUT"] ?? ""
let pb = NSPasteboard.general

func saveImage(_ data: Data) -> Bool {
    guard let rep = NSBitmapImageRep(data: data),
          let png = rep.representation(using: .png, properties: [:]) else { return false }
    do { try png.write(to: URL(fileURLWithPath: outPath)) } catch { return false }
    return FileManager.default.fileExists(atPath: outPath)
}

if let pngData = pb.data(forType: .png), saveImage(pngData) {
    print(outPath)
    exit(0)
}
if let tiffData = pb.data(forType: .tiff), saveImage(tiffData) {
    print(outPath)
    exit(0)
}
FileHandle.standardError.write("no image on clipboard\n".data(using: .utf8)!)
exit(1)
SWIFT