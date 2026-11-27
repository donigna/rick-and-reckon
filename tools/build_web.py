#!/usr/bin/env python3
"""
Web (HTML5 / WebGL) builder for LÖVE 11.x project using love.js.
Produces a ready-to-upload zip file for itch.io.
"""

import os
import sys
import shutil
import subprocess
import zipfile
import json
import uuid

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DIST_DIR = os.path.join(ROOT_DIR, "dist")
WEB_OUT_DIR = os.path.join(DIST_DIR, "web")
LOVE_FILE = os.path.join(DIST_DIR, "game.love")
RELEASE_ZIP = os.path.join(DIST_DIR, "risk-and-reckon-web.zip")

INCLUDE_FOLDERS = ["core", "data", "states", "ui", "lib", "shaders", "assets"]
INCLUDE_FILES = ["main.lua", "conf.lua"]

MEMORY_BYTES = 67108864  # 64 MB

HTML_TEMPLATE = """<!doctype html>
<html lang="en-us">
  <head>
    <meta charset="utf-8">
    <meta http-equiv="Content-Type" content="text/html; charset=utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1, shrink-to-fit=no, minimum-scale=1, maximum-scale=1, user-scalable=no">
    <title>Risk & Reckon</title>
    <style>
      * {
        box-sizing: border-box;
        margin: 0;
        padding: 0;
      }
      html, body {
        width: 100%;
        height: 100%;
        overflow: hidden;
        background-color: #0d1117;
        display: flex;
        align-items: center;
        justify-content: center;
      }
      #canvas {
        display: block;
        visibility: hidden;
        outline: none;
        image-rendering: pixelated;
        image-rendering: crisp-edges;
        max-width: 100vw;
        max-height: 100vh;
        aspect-ratio: 16 / 9;
        object-fit: contain;
      }
      #loadingCanvas {
        display: block;
        max-width: 100vw;
        max-height: 100vh;
        aspect-ratio: 16 / 9;
      }
    </style>
  </head>
  <body>
    <canvas id="loadingCanvas" width="1280" height="720"></canvas>
    <canvas id="canvas" oncontextmenu="event.preventDefault()"></canvas>

    <script type="text/javascript">
      var loadingContext = document.getElementById('loadingCanvas').getContext('2d');
      function drawLoadingText(text) {
        var canvas = loadingContext.canvas;
        loadingContext.fillStyle = "#0d1117";
        loadingContext.fillRect(0, 0, canvas.width, canvas.height);

        loadingContext.font = '28px sans-serif';
        loadingContext.textAlign = 'center';
        loadingContext.fillStyle = "#4ade80";
        loadingContext.fillText("Risk & Reckon", canvas.width / 2, canvas.height / 2 - 30);

        loadingContext.font = '20px sans-serif';
        loadingContext.fillStyle = "#94a3b8";
        loadingContext.fillText(text, canvas.width / 2, canvas.height / 2 + 20);
      }

      window.onload = function() { window.focus(); };
      window.onclick = function() { window.focus(); };

      // Prevent scrolling on space / arrow keys in browser
      window.addEventListener("keydown", function(e) {
        if ([32, 37, 38, 39, 40].indexOf(e.keyCode) > -1) {
          e.preventDefault();
        }
      }, false);

      var Module = {
        arguments: ["./game.love"],
        INITIAL_MEMORY: __MEMORY_BYTES__,
        printErr: console.error.bind(console),
        canvas: (function() {
          var canvas = document.getElementById('canvas');
          canvas.addEventListener("webglcontextlost", function(e) {
            alert('WebGL context lost. Please reload the page.');
            e.preventDefault();
          }, false);
          return canvas;
        })(),
        setStatus: function(text) {
          if (text) {
            drawLoadingText(text);
          } else if (Module.remainingDependencies === 0) {
            document.getElementById('loadingCanvas').style.display = 'none';
            document.getElementById('canvas').style.visibility = 'visible';
          }
        },
        totalDependencies: 0,
        remainingDependencies: 0,
        monitorRunDependencies: function(left) {
          this.remainingDependencies = left;
          this.totalDependencies = Math.max(this.totalDependencies, left);
          Module.setStatus(left ? 'Loading... (' + (this.totalDependencies - left) + '/' + this.totalDependencies + ')' : 'Done.');
        }
      };

      Module.setStatus('Downloading...');

      window.onerror = function(event) {
        Module.setStatus('Error loading game: see console');
      };

      var applicationLoad = function(e) {
        Love(Module);
      };
    </script>
    <script type="text/javascript" src="game.js"></script>
    <script async type="text/javascript" src="love.js" onload="applicationLoad(this)"></script>
  </body>
</html>
"""

def package_love():
    print("[1/4] Packaging game into game.love...")
    os.makedirs(DIST_DIR, exist_ok=True)
    with zipfile.ZipFile(LOVE_FILE, "w", zipfile.ZIP_DEFLATED) as z:
        for f in INCLUDE_FILES:
            full = os.path.join(ROOT_DIR, f)
            if os.path.exists(full):
                z.write(full, f)
        for folder in INCLUDE_FOLDERS:
            folder_path = os.path.join(ROOT_DIR, folder)
            if not os.path.exists(folder_path):
                continue
            for root, dirs, files in os.walk(folder_path):
                for f in sorted(files):
                    full = os.path.join(root, f)
                    rel = os.path.relpath(full, ROOT_DIR)
                    arcname = rel.replace(os.path.sep, "/")
                    z.write(full, arcname)
    size_kb = os.path.getsize(LOVE_FILE) / 1024
    print(f"      Created {LOVE_FILE} ({size_kb:.1f} KB)")

def build_web():
    print("[2/4] Generating WebGL build using love.js (compatibility mode)...")
    if os.path.exists(WEB_OUT_DIR):
        shutil.rmtree(WEB_OUT_DIR)
    os.makedirs(WEB_OUT_DIR, exist_ok=True)

    # Use love.js installed in node_modules or run npx
    love_cli = os.path.join(ROOT_DIR, "node_modules", "love.js", "index.js")
    if os.path.exists(love_cli):
        cmd = [sys.executable, "-c", ""]  # placeholder
        # Run node directly
        node_cmd = ["node", love_cli, LOVE_FILE, WEB_OUT_DIR, "-t", "Risk and Reckon", "-m", str(MEMORY_BYTES), "-c"]
    else:
        node_cmd = ["npx.cmd" if sys.platform == "win32" else "npx", "--yes", "love.js", LOVE_FILE, WEB_OUT_DIR, "-t", "Risk and Reckon", "-m", str(MEMORY_BYTES), "-c"]

    print("      Running:", " ".join(node_cmd))
    res = subprocess.run(node_cmd, cwd=ROOT_DIR, capture_output=True, text=True)
    if res.returncode != 0:
        print("STDERR:", res.stderr)
        print("STDOUT:", res.stdout)
        raise RuntimeError("love.js build failed!")

def optimize_html():
    print("[3/4] Customizing index.html for itch.io iframe & canvas scaling...")
    index_path = os.path.join(WEB_OUT_DIR, "index.html")
    html_content = HTML_TEMPLATE.replace("__MEMORY_BYTES__", str(MEMORY_BYTES))
    with open(index_path, "w", encoding="utf-8") as f:
        f.write(html_content)
    print("      Optimized index.html written.")

def package_zip():
    print("[4/4] Creating itch.io release zip archive...")
    if os.path.exists(RELEASE_ZIP):
        os.remove(RELEASE_ZIP)
    with zipfile.ZipFile(RELEASE_ZIP, "w", zipfile.ZIP_DEFLATED) as z:
        for root, dirs, files in os.walk(WEB_OUT_DIR):
            for f in sorted(files):
                full = os.path.join(root, f)
                rel = os.path.relpath(full, WEB_OUT_DIR)
                arcname = rel.replace(os.path.sep, "/")
                z.write(full, arcname)
    size_mb = os.path.getsize(RELEASE_ZIP) / (1024 * 1024)
    print(f"      Created {RELEASE_ZIP} ({size_mb:.2f} MB)")
    print("\nSUCCESS! Ready to upload to itch.io:")
    print(f"Archive: {RELEASE_ZIP}")

if __name__ == "__main__":
    package_love()
    build_web()
    optimize_html()
    package_zip()
