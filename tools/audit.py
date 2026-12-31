#!/usr/bin/env python3
"""Rule 4 static audit & asset parity verifier for Belt Runner."""
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
lua_files = sorted(p for p in ROOT.rglob("*.lua") if ".git" not in p.parts)
errors = []

def analyze_lua(text):
    i, n, line = 0, len(text), 1
    code_tokens, errs, block_stack, bracket_stack = [], [], [], []
    top_level_locals = 0
    while i < n:
        c = text[i]
        if c == "\n":
            line += 1; i += 1; continue
        if c.isspace():
            i += 1; continue
        if text.startswith("--", i):
            i += 2
            m = re.match(r"\[(=*)\[", text[i:])
            if m:
                end_pat = "]" + m.group(1) + "]"
                end = text.find(end_pat, i + len(m.group(0)))
                if end == -1:
                    errs.append(f"L{line}: Unfinished long comment"); break
                line += text[i:end + len(end_pat)].count("\n")
                i = end + len(end_pat)
            else:
                end = text.find("\n", i)
                if end == -1: break
                i = end
            continue
        m = re.match(r"\[(=*)\[", text[i:])
        if m:
            end_pat = "]" + m.group(1) + "]"
            end = text.find(end_pat, i + len(m.group(0)))
            if end == -1:
                errs.append(f"L{line}: Unfinished long string"); break
            line += text[i:end + len(end_pat)].count("\n")
            code_tokens.append(("str", line))
            i = end + len(end_pat); continue
        if c in ("'", '"'):
            quote, start_line = c, line
            i += 1
            closed = False
            while i < n:
                ch = text[i]
                if ch == "\\" and i + 1 < n:
                    if text[i + 1] == "\n": line += 1
                    i += 2; continue
                if ch == quote:
                    closed = True; i += 1; break
                if ch == "\n": break
                i += 1
            if not closed: errs.append(f"L{start_line}: Unfinished string literal")
            code_tokens.append(("str", start_line)); continue
        if c.isalpha() or c == "_":
            j = i + 1
            while j < n and (text[j].isalnum() or text[j] == "_"): j += 1
            word = text[i:j]
            is_field = bool(code_tokens and code_tokens[-1][0] in (".", ":"))
            if not is_field:
                if word == "local" and len(block_stack) == 0:
                    top_level_locals += 1
                if word in ("function", "if", "do", "repeat"):
                    block_stack.append((word, line))
                elif word == "end":
                    if not block_stack or block_stack[-1][0] == "repeat":
                        errs.append(f"L{line}: Unexpected 'end'")
                    else:
                        block_stack.pop()
                elif word == "until":
                    if not block_stack or block_stack[-1][0] != "repeat":
                        errs.append(f"L{line}: Unexpected 'until'")
                    else:
                        block_stack.pop()
            code_tokens.append((word if not is_field else "field", line))
            i = j; continue
        if c in ("(", "{", "["):
            bracket_stack.append((c, line)); code_tokens.append((c, line)); i += 1; continue
        if c in (")", "}", "]"):
            exp = {")": "(", "}": "{", "]": "["}[c]
            if not bracket_stack or bracket_stack[-1][0] != exp:
                errs.append(f"L{line}: Mismatched '{c}'")
            else:
                bracket_stack.pop()
            code_tokens.append((c, line)); i += 1; continue
        code_tokens.append((c, line)); i += 1
    if block_stack: errs.append(f"Unclosed blocks at EOF: {block_stack[:5]}")
    if bracket_stack: errs.append(f"Unclosed brackets at EOF: {bracket_stack[:5]}")
    return errs, top_level_locals

print(f"Auditing {len(lua_files)} Lua files in {ROOT}")
for f in lua_files:
    rel = f.relative_to(ROOT).as_posix()
    raw = f.read_bytes()
    if b"\r" in raw: errors.append(f"{rel}: contains CR line endings")
    if any(b >= 128 for b in raw): errors.append(f"{rel}: contains non-ASCII bytes")
    text = raw.decode("utf-8")
    errs, top_locals = analyze_lua(text)
    for e in errs: errors.append(f"{rel}: {e}")
    if top_locals >= 120: errors.append(f"{rel}: top-level locals {top_locals} >= 120")
    for mod in re.findall(r'\brequire\s*\(\s*["\']([^"\']+)["\']\s*\)', text):
        if not ((ROOT / (mod.replace(".", "/") + ".lua")).is_file() or (ROOT / mod.replace(".", "/") / "init.lua").is_file()):
            errors.append(f"{rel}: missing require('{mod}')")
    for ap in re.findall(r'["\'](assets/[^"\']+)["\']', text):
        if "%" not in ap and not ap.endswith("/") and not (ROOT / ap).is_file():
            errors.append(f"{rel}: missing asset '{ap}'")

# Check earthKeys / marsKeys / mars2Keys 1:1 with disk
at = (ROOT / "src/assets.lua").read_text()
for varname, folder in (("earthKeys", "earth"), ("marsKeys", "mars"), ("mars2Keys", "mars2")):
    m = re.search(rf"local\s+{varname}\s*=\s*\{{([^}}]+)\}}", at)
    if m:
        keys = set(re.findall(r'"([^"]+)"', m.group(1)))
        disk = {p.stem for p in (ROOT / "assets" / folder).glob("*.png")}
        if keys != disk:
            errors.append(f"assets/{folder} mismatch: missing={sorted(keys-disk)} extra={sorted(disk-keys)}")

if errors:
    print("RULE 4 AUDIT FAILED:")
    for e in errors: print("  -", e)
    sys.exit(1)
print("RULE 4 AUDIT PASSED (0 errors).")
