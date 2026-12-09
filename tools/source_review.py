#!/usr/bin/env python3
"""Source review: a generated inventory of every claim the app shows, merged into a durable,
human-edited record (docs/SOURCE-REVIEW.csv).

Run after any content change:   python3 tools/source_review.py
Test the merge rules:           python3 -I tools/test_source_review.py

Merge rules (a person's work is never thrown away):
- Same row ID, same text and sources: the review is kept as it is.
- Same row ID, changed text or sources: status becomes "changed: recheck". The supporting passage
  and notes stay; the old decision and date move into notes; decision and date are cleared.
- Row no longer in the app: kept as "removed from app" if anyone had worked on it, otherwise dropped.
- New row: "not reviewed".
Nothing is ever marked reviewed by this script. Only a person sets review_status to "reviewed".

Row IDs are stable: they come from content keys (and a contact's kind and value), never from position.
Card sentences are not listed: they restate the student's own confirmed facts, not procedure, and are
covered by the honesty tests. Suggested questions are questions, not claims.
"""
import csv, hashlib, json, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CONTENT = ROOT / "PrimoPasso/Resources/content-en.json"
SHEET = ROOT / "docs/SOURCE-REVIEW.csv"

GENERATED = ["id", "section", "kind", "sentence", "source_urls", "scope", "claim_hash"]
HUMAN = ["review_status", "supporting_passage", "checked_by", "checked_on", "decision", "notes"]
COLUMNS = GENERATED + HUMAN
NOT_REVIEWED, CHANGED, REMOVED = "not reviewed", "changed: recheck", "removed from app"

SECTIONS = ["1. Next moves", "2. Timing and eligibility", "3. Documents and fees",
            "4. Help topics and glossary", "5. Contacts and eligibility", "6. Scope messages",
            "7. Rehearsal scenario"]


def inventory(content: dict) -> list[dict]:
    """Every reviewable sentence, in Codex's review order, with a stable ID."""
    src = {s["id"]: s for s in content["sources"]}
    tasks = {t["id"]: t for t in content["tasks"]}
    resources = {r["id"]: r for r in content["resources"]}
    rows: list[dict] = []

    def add(section, kind, key, text, ids):
        if not text:
            return
        ids = sorted(set(ids))
        urls = " ; ".join(src[i]["url"] for i in ids if i in src) or "NO SOURCE LISTED"
        scope = " ; ".join(src[i]["scope"] for i in ids if i in src)
        digest = hashlib.sha256(f"{text}\n{urls}".encode()).hexdigest()[:12]
        rows.append({"id": key, "section": section, "kind": kind, "sentence": text,
                     "source_urls": urls, "scope": scope, "claim_hash": digest})

    s = SECTIONS
    for k, m in sorted(content["story"]["nextMoves"].items()):
        add(s[0], "sourced claim", f"story.nextMoves.{k}.sourcedNote", m["sourcedNote"], m["sourceIDs"])
        add(s[0], "app suggestion", f"story.nextMoves.{k}.suggestion", m["suggestion"], m["sourceIDs"])
    for t in content["tasks"]:
        ids = t["sourceIDs"]
        for field in ("summary", "whyItMatters", "whatToSay", "whatHappensNext"):
            add(s[1], "sourced claim", f"tasks.{t['id']}.{field}", t.get(field), ids)
        for n, step in enumerate(t["whatToDo"]):
            text = step["text"] if isinstance(step, dict) else step
            # Steps have no IDs; the hash of their text keeps the ID stable when steps are reordered.
            add(s[1], "sourced claim", f"tasks.{t['id']}.whatToDo.{hashlib.sha256(text.encode()).hexdigest()[:8]}", text, ids)
    for t in content["tasks"]:
        ids = t["sourceIDs"]
        add(s[2], "sourced claim", f"tasks.{t['id']}.costNote", t.get("costNote"), ids)
        for item in t["whatToBring"]:
            base = f"tasks.{t['id']}.whatToBring.{item['id']}"
            add(s[2], "sourced claim", base, item["title"] + (f" ({item['detail']})" if item.get("detail") else ""), ids)
            add(s[2], "app suggestion", f"{base}.ifMissing", item.get("ifMissing"), ids)
            add(s[2], "sourced claim", f"{base}.poliToNote", item.get("poliToNote"), ids)
    for h in content["helpTopics"]:
        ids = [i for tid in h["taskIDs"] for i in tasks.get(tid, {}).get("sourceIDs", [])]
        ids += [i for rid in h["resourceIDs"] for i in resources.get(rid, {}).get("sourceIDs", [])]
        add(s[3], "sourced claim", f"helpTopics.{h['id']}.summary", h["summary"], ids)
    for g in content["glossary"]:
        add(s[3], "sourced claim", f"glossary.{g['id']}.plain", g["plain"], g["sourceIDs"])
        add(s[3], "sourced claim", f"glossary.{g['id']}.detail", g.get("detail"), g["sourceIDs"])
    for r in content["resources"]:
        ids, base = r["sourceIDs"], f"resources.{r['id']}"
        add(s[4], "sourced claim", f"{base}.summary", r["summary"], ids)
        add(s[4], "sourced claim", f"{base}.whyItHelps", r.get("whyItHelps"), ids)
        for offer in r.get("offers", []):
            add(s[4], "sourced claim", f"{base}.offers.{offer}", offer, ids)
        add(s[4], "sourced claim", f"{base}.contactNote", r.get("contactNote"), ids)
        for c in r["contacts"]:
            add(s[4], "contact", f"{base}.contact.{c['kind']}:{c['value']}", f"{c['label']}: {c['value']}",
                [c["sourceID"]] if c.get("sourceID") else ids)
    for m in content["scopeMessages"]:
        base = f"scopeMessages.{m['reason']}"
        add(s[5], "app guidance", f"{base}.title", m["title"], [])
        add(s[5], "app guidance", f"{base}.body", m["body"], [])
        for sug in m["suggestions"]:
            add(s[5], "app suggestion", f"{base}.suggestion.{hashlib.sha256(sug.encode()).hexdigest()[:8]}", sug, [])
    for n in content["rehearsal"]["nodes"]:
        if n["speaker"] != "student":   # staff and guide lines describe procedure; student lines are tested
            add(s[6], "authored scenario", f"rehearsal.{n['id']}.text", n["text"], [])
        add(s[6], "authored scenario", f"rehearsal.{n['id']}.note", n.get("note"), [])

    ids = [r["id"] for r in rows]
    dupes = {i for i in ids if ids.count(i) > 1}
    if dupes:
        raise ValueError(f"duplicate row IDs: {sorted(dupes)}")
    return rows


def has_work(row: dict) -> bool:
    return any(row.get(c, "").strip() for c in HUMAN if c != "review_status") or \
        row.get("review_status", NOT_REVIEWED) not in ("", NOT_REVIEWED)


def merge(new_rows: list[dict], old_rows: list[dict]) -> list[dict]:
    old = {r["id"]: r for r in old_rows}
    out = []
    for r in new_rows:
        row = dict(r)
        prev = old.pop(r["id"], None)
        if prev is None or not has_work(prev):
            row.update({c: "" for c in HUMAN}, review_status=NOT_REVIEWED)
        elif prev.get("claim_hash") == r["claim_hash"]:
            row.update({c: prev.get(c, "") for c in HUMAN})
        else:
            history = f"Previous decision ({prev.get('checked_on') or 'undated'}): {prev.get('decision') or 'none'}."
            notes = " ".join(x for x in (history, prev.get("notes", "").strip()) if x)
            row.update(review_status=CHANGED, supporting_passage=prev.get("supporting_passage", ""),
                       checked_by="", checked_on="", decision="", notes=notes)
        out.append(row)
    for prev in old.values():
        if has_work(prev):
            kept = {c: prev.get(c, "") for c in COLUMNS}
            kept["review_status"] = REMOVED
            out.append(kept)
    return out


def read(path: pathlib.Path) -> list[dict]:
    if not path.exists():
        return []
    with path.open(newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def write(path: pathlib.Path, rows: list[dict]) -> None:
    tmp = path.with_suffix(".tmp")
    with tmp.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=COLUMNS)
        w.writeheader()
        w.writerows(rows)
    tmp.replace(path)   # never leaves a half-written record


def run(content_path=CONTENT, sheet_path=SHEET) -> dict:
    rows = merge(inventory(json.loads(pathlib.Path(content_path).read_text())), read(pathlib.Path(sheet_path)))
    write(pathlib.Path(sheet_path), rows)
    counts: dict = {}
    for r in rows:
        counts[r["review_status"]] = counts.get(r["review_status"], 0) + 1
    return counts


if __name__ == "__main__":
    print(run(*sys.argv[1:3]) if len(sys.argv) > 1 else run())
