#!/usr/bin/env python3
"""Check the design handoff using only Python's standard library.

Use --sync-preview after changing tokens.json to update the offline HTML payload.
This verifies reference data, not rendered Flutter or browser accessibility.
"""

import argparse
from html.parser import HTMLParser
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parent
PAYLOAD = re.compile(
    r'(<script id="design-tokens" type="application/json">)(.*?)(</script>)',
    re.DOTALL,
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def luminance(hex_color):
    channels = [int(hex_color[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]
    return sum(c * weight for c, weight in zip(linear, (0.2126, 0.7152, 0.0722)))


def contrast(foreground, background):
    light, dark = sorted((luminance(foreground), luminance(background)), reverse=True)
    return (light + 0.05) / (dark + 0.05)


class PreviewParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.ids = set()
        self.links = []
        self.tones = set()
        self.swatches = set()
        self.css = ""
        self.in_style = False

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if "id" in attrs:
            require(attrs["id"] not in self.ids, f'Duplicate HTML id: {attrs["id"]}')
            self.ids.add(attrs["id"])
        if "href" in attrs:
            self.links.append(attrs["href"])
        if "data-tone" in attrs:
            self.tones.add(attrs["data-tone"])
        if "data-swatch" in attrs:
            self.swatches.add(attrs["data-swatch"])
        self.css += attrs.get("style", "")
        if tag == "style":
            self.in_style = True
        if tag in ("script", "img", "link"):
            source = attrs.get("src", attrs.get("href", ""))
            require(not source.startswith(("http:", "https:", "//")), "Preview must work offline")

    def handle_endtag(self, tag):
        if tag == "style":
            self.in_style = False

    def handle_data(self, data):
        if self.in_style:
            self.css += data


def check_link(link, base, ids=None):
    if re.match(r"[a-z]+:", link):
        return
    path, _, fragment = link.partition("#")
    if path:
        require((base / path).exists(), f"Broken local link: {base / path}")
    elif fragment and ids is not None:
        require(fragment in ids, f"Missing HTML fragment: #{fragment}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sync-preview", action="store_true")
    args = parser.parse_args()
    tokens = json.loads((ROOT / "tokens.json").read_text())
    html_path = ROOT / "preview.html"
    html = html_path.read_text()
    require(len(PAYLOAD.findall(html)) == 1, "Expected exactly one preview token payload")
    if args.sync_preview:
        payload = json.dumps(tokens, ensure_ascii=False, separators=(",", ":"))
        html = PAYLOAD.sub(lambda match: match[1] + payload + match[3], html)
        html_path.write_text(html)
        print("Updated preview's offline token payload.")
    require(json.loads(PAYLOAD.search(html)[2]) == tokens, "Preview tokens differ; run with --sync-preview")
    require(tokens["version"] == 1, "Unsupported token version")
    require(set(tokens["color"]) == {"light", "dark"}, "Both color modes required")
    require(set(tokens["tone"]) == {"light", "dark"}, "Both tone modes required")
    require(set(tokens["color"]["light"]) == set(tokens["color"]["dark"]), "Color roles must match")
    expected_tones = {"draft", "active", "paused", "finished", "archived", "answered", "unanswered"}
    checks = []
    surfaces = [
        "surface", "surfaceContainerLowest", "surfaceContainerLow", "surfaceContainer",
        "surfaceContainerHigh", "surfaceContainerHighest",
    ]
    for mode in ("light", "dark"):
        colors = tokens["color"][mode]
        require(set(tokens["tone"][mode]) == expected_tones, f"{mode}: incomplete tones")
        for role, value in colors.items():
            require(re.fullmatch(r"#[0-9A-F]{6}", value), f"{mode}.{role}: invalid hex")
        pairs = [(fg, bg, 4.5) for fg in ("onSurface", "onSurfaceVariant") for bg in surfaces]
        for role in ("Primary", "Secondary", "Tertiary", "Error"):
            pairs.extend([
                ("on" + role, role[0].lower() + role[1:], 4.5),
                ("on" + role + "Container", role[0].lower() + role[1:] + "Container", 4.5),
            ])
        pairs.extend([
            ("onInverseSurface", "inverseSurface", 4.5),
            ("inversePrimary", "inverseSurface", 4.5),
        ])
        for surface in surfaces:
            pairs.extend([
                ("primary", surface, 4.5),
                ("error", surface, 4.5),
                ("outline", surface, 3.0),
            ])
        for foreground, background, threshold in pairs:
            ratio = contrast(colors[foreground], colors[background])
            checks.append((ratio, threshold, f"{mode}.{foreground} on {background}"))
        for name, tone in tokens["tone"][mode].items():
            for key in ("container", "onContainer"):
                require(re.fullmatch(r"#[0-9A-F]{6}", tone[key]), f"{mode}.{name}.{key}: invalid hex")
            require(tone["icon"] == tokens["tone"]["light"][name]["icon"], f"{name}: icon changes by theme")
            checks.append((contrast(tone["onContainer"], tone["container"]), 4.5, f"{mode}.{name}"))
    for group in ("space", "radius", "size"):
        require(all(isinstance(v, (int, float)) and v > 0 for v in tokens[group].values()), f"Invalid {group}")
    require(tokens["size"]["minimumTapTarget"] >= 48, "Tap targets below 48")
    for role, spec in tokens["type"].items():
        require(spec["lineHeight"] >= spec["size"] > 0, f"Invalid line height: {role}")
        require(spec["weight"] in range(100, 1000, 100), f"Invalid font weight: {role}")
    for role, value in tokens["state"].items():
        require(0 <= value <= 1, f"Invalid state opacity: {role}")
    require(tokens["motion"]["reducedMotion"] == 0, "Reduced motion must remove optional animation")
    for ratio, threshold, label in checks:
        require(ratio >= threshold, f"Contrast {label}: {ratio:.2f}:1 < {threshold}:1")

    preview = PreviewParser()
    preview.feed(html)
    require(preview.tones <= expected_tones, "Unknown preview tone")
    require(preview.swatches <= set(tokens["color"]["light"]), "Unknown preview swatch")
    known_variables = set(tokens["color"]["light"]) | {"n"}
    known_variables |= {f"tone-{name}-{role}" for name in expected_tones for role in ("container", "onContainer")}
    used_variables = set(re.findall(r"var\(--([\w-]+)", preview.css))
    require(used_variables <= known_variables, f"Unknown CSS variables: {used_variables - known_variables}")
    for link in preview.links:
        check_link(link, ROOT, preview.ids)
    for path in (ROOT / "README.md", ROOT.parent.parent / "AGENTS.md"):
        for link in re.findall(r"\]\(([^)]+)\)", path.read_text()):
            check_link(link, path.parent)
    weakest = min(checks, key=lambda entry: entry[0])
    print(f"PASS: {len(checks)} contrast pairs across light/dark; lowest checked ratio {weakest[0]:.2f}:1 ({weakest[2]}).")
    print("PASS: token structure, offline preview payload, CSS roles, HTML IDs/fragments, and local documentation links.")
    print("Not checked: rendered layout, actual Flutter mapping, TalkBack, or browser interaction.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        sys.exit(1)
