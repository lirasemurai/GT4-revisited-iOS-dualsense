#!/usr/bin/env python3
"""Fail the build or upstream sync if the original iOS trigger bridge is lost."""
from hashlib import sha1
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[1]
bridge = root / "engine/gt3r/src/input/ios_dualsense.mm"
ffb = root / "engine/gt3r/src/input/force_feedback.cpp"
cmake = root / "CMakeLists.txt"
expected = "13efa6cfc44b1208a3b3a056b3e1a5175da27eed"

def require(condition, reason):
    if not condition:
        sys.exit("DualSense validation failed: " + reason)

require(bridge.is_file(), "native Objective-C++ bridge is missing")
data = bridge.read_bytes()
# Git blob ID includes the byte length; this preserves the original implementation
# (including its single-controller safety check, modes and numeric mappings).
actual = sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
require(actual == expected, "native bridge changed; review its behavior intentionally before updating this guard")
text = ffb.read_text(encoding="utf-8-sig")
cm = cmake.read_text(encoding="utf-8-sig")
require(re.search(r'if\s*\(\s*IOS\s*\)[\s\S]*?target_sources\s*\(\s*gt3r_engine\s+PRIVATE\s+"?\$\{GT3R_DIR\}/src/input/ios_dualsense\.mm"?\s*\)[\s\S]*?target_link_libraries\s*\(\s*gt3r_engine\s+PUBLIC\s+"-framework GameController"\s*\)', cm),
        "bridge is not compiled and GameController is not linked by the GT4 iOS build")
require(re.search(r'#if defined\(SDL_PLATFORM_IOS\)\s+extern "C" bool gt4r_ios_send_dualsense\(const unsigned char\*, const unsigned char\*\);\s+#endif', text),
        "C bridge declaration missing")
require(re.search(r'void ForceFeedback::send_triggers\([^\n]*\)\s*\{\s*#if defined\(SDL_PLATFORM_IOS\)\s*if\s*\(gt4r_ios_send_dualsense\(left\.data\(\),\s*right\.data\(\)\)\)\s*return;\s*#endif', text),
        "iOS trigger path is not called before SDL fallback")
require(re.search(r'SDL_SendGamepadEffect\(d\.gamepad,\s*pkt\.data\(\)', text), "native SDL fallback missing")
require(re.search(r'send_triggers\(d,\s*ffb::trigger_off\(\),\s*ffb::trigger_off\(\)\)', text), "stop/reset path missing")
require(re.search(r'send_triggers\(d,\s*l,\s*r\)', text), "live race trigger path missing")
print("PASS: original iOS bridge, GameController link, racing/stop/fallback hooks.")
