#!/usr/bin/env python3
"""Source review: a generated inventory of every claim the app shows, merged into a durable,
human-edited record (docs/SOURCE-REVIEW.csv).

Run after any content change:   python3 tools/source_review.py
Test the merge rules:           python3 -I tools/test_source_review.py

Merge rules (a person's work is never thrown away):
- Same row ID, same fingerprint: the review is kept as it is.
- Same row ID, changed text or sources: status becomes "changed: recheck". The supporting passage
  and notes stay; the old decision and date move into notes; decision and date are cleared.
- Row no longer in the app: kept as "removed from app" if anyone had worked on it, otherwise dropped.
- New row: "not reviewed".
Nothing is ever marked reviewed by this script. Only a person sets review_status to "reviewed".

Row IDs are stable: they come from content keys (and a contact's kind and value), never from position.
- Row back in the app after "removed from app": "reappeared: recheck", with the old review in notes.
Every history entry keeps the reviewer's name, date, decision and the claim fingerprint it applied to.

A row's fingerprint covers its text, its applicability (required or optional, PoliTO-only, provenance)
and its sources' URLs and scope, so changing any of these asks for a recheck.

Coverage is exact: FIELD_POLICY lists every content field as reviewed or excluded with a reason.
Questions are listed too, because questions can carry assumptions. Rows with NO SOURCE LISTED
(authored dialogue, app guidance) still need a person to decide: dialogue only, or a procedural claim
that needs evidence. Decisions: keep, reword (give text), qualify, remove, dialogue only.
"""
import csv, hashlib, json, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CONTENT = ROOT / "PrimoPasso/Resources/content-en.json"
SHEET = ROOT / "docs/SOURCE-REVIEW.csv"

GENERATED = ["id", "section", "kind", "sentence", "applicability", "source_urls", "scope", "claim_hash"]
HUMAN = ["review_status", "supporting_passage", "checked_by", "checked_on", "decision", "notes"]
COLUMNS = GENERATED + HUMAN
NOT_REVIEWED, CHANGED, REMOVED, REAPPEARED = "not reviewed", "changed: recheck", "removed from app", "reappeared: recheck"

SECTIONS = ["1. Next moves", "2. Timing and eligibility", "3. Documents and fees",
            "4. Help topics and glossary", "5. Contacts and eligibility", "6. Scope and app guidance",
            "7. Rehearsal and story scenario", "8. Questions (check their assumptions)"]

# Every field of every content entity is either reviewed (a row, or part of a row's applicability
# and fingerprint) or excluded with a reason. A new field fails the tests until it is classified here.
FIELD_POLICY = {
    "task": {"covered": {"summary", "whyItMatters", "whatToSay", "whatHappensNext", "whatToDo", "whatToBring",
                         "costNote", "prerequisites", "parallelWith", "sourceIDs"},
             "excluded": {"id": "identifier", "title": "label naming the step", "shortTitle": "label",
                          "symbol": "icon", "kind": "app structure", "resourceIDs": "links (resources reviewed separately)",
                          "glossaryIDs": "links (glossary reviewed separately)"}},
    "item": {"covered": {"title", "detail", "ifMissing", "poliToNote", "optional"},
             "excluded": {"id": "identifier", "documentID": "link to the card's document fact (honesty-tested)"}},
    "step": {"covered": {"text", "poliToOnly"}, "excluded": {}},
    "resource": {"covered": {"name", "summary", "whyItHelps", "offers", "contactNote", "contacts", "suggestedQuestions",
                             "provenance", "contactVerification", "poliToOnly", "sourceIDs"},
                 "excluded": {"id": "identifier", "kind": "app structure"}},
    "contact": {"covered": {"label", "value", "kind", "sourceID"}, "excluded": {}},
    "glossary": {"covered": {"term", "plain", "detail", "sourceIDs"}, "excluded": {"id": "identifier"}},
    "help": {"covered": {"summary", "taskIDs", "resourceIDs"},
             "excluded": {"id": "identifier", "title": "label", "keywords": "matching words, not shown as claims"}},
    "scope": {"covered": {"title", "body", "suggestions"}, "excluded": {"reason": "identifier"}},
    "move": {"covered": {"action", "sourcedNote", "suggestion", "supportQuestion", "sourceIDs"},
             "excluded": {"taskID": "link"}},
    "node": {"covered": {"text", "note"},
             "excluded": {"id": "identifier", "speaker": "used to route student lines to the honesty tests",
                          "choices": "student statements: honesty-tested (Stage6Rehearsal)", "claims": "honesty metadata",
                          "glossaryIDs": "links", "isEnd": "app structure"}},
    "story": {"covered": {"nextMoves", "supportPeopleNote", "momentStaffLine", "momentStaffLineEnglish",
                          "bookendTitle", "bookendStaffLine", "bookendNote"},
              "excluded": {"creatorOpeningParagraphs": "Kapil's own account: he approves it, no source applies",
                           "creatorClosingParagraphs": "Kapil's own account: he approves it, no source applies",
                           "demoStudentName": "fictional name", "demoStudentDescription": "fictional sample's scope",
                           "sceneLabel": "label", "momentReconstructionNote": "label saying it is not a transcript",
                           "momentTermIDs": "links", "explainIntro": "instructions for the demo",
                           "unsureAnswer": "a question the student asks (honesty-reviewed)"}},
    "rehearsal": {"covered": {"setting", "disclaimer", "nodes"}, "excluded": {"startNodeID": "app structure"}},
}
# Not listed at all: `phrases` (card sentences restate the student's own confirmed facts and are
# honesty-tested) and `sources` (their URL and scope are part of every row's fingerprint).


def entities(content: dict) -> dict:
    """Content objects grouped by FIELD_POLICY entity type."""
    tasks = content["tasks"]
    return {
        "task": tasks,
        "item": [i for t in tasks for i in t["whatToBring"]],
        "step": [st for t in tasks for st in t["whatToDo"] if isinstance(st, dict)],
        "resource": content["resources"],
        "contact": [c for r in content["resources"] for c in r["contacts"]],
        "glossary": content["glossary"],
        "help": content["helpTopics"],
        "scope": content["scopeMessages"],
        "move": list(content["story"]["nextMoves"].values()),
        "node": content["rehearsal"]["nodes"],
        "story": [content["story"]],
        "rehearsal": [content["rehearsal"]],
    }


def short_hash(text: str) -> str:
    return hashlib.sha256(text.encode()).hexdigest()[:8]


def inventory(content: dict) -> list[dict]:
    """Every reviewable sentence, in Codex's review order, with a stable ID."""
    src = {s["id"]: s for s in content["sources"]}
    tasks = {t["id"]: t for t in content["tasks"]}
    resources = {r["id"]: r for r in content["resources"]}
    rows: list[dict] = []

    def add(section, kind, key, text, ids, applicability=""):
        if not text:
            return
        ids = sorted(set(ids))
        urls = " ; ".join(src[i]["url"] for i in ids if i in src) or "NO SOURCE LISTED"
        scope = " ; ".join(src[i]["scope"] for i in ids if i in src)
        # Everything that changes what the sentence means for a student is in the fingerprint.
        digest = hashlib.sha256(f"{text}\n{applicability}\n{urls}\n{scope}".encode()).hexdigest()[:12]
        rows.append({"id": key, "section": section, "kind": kind, "sentence": text, "applicability": applicability,
                     "source_urls": urls, "scope": scope, "claim_hash": digest})

    s = SECTIONS
    for k, m in sorted(content["story"]["nextMoves"].items()):
        base = f"story.nextMoves.{k}"
        add(s[0], "app suggestion", f"{base}.action", m["action"], m["sourceIDs"])
        add(s[0], "sourced claim", f"{base}.sourcedNote", m["sourcedNote"], m["sourceIDs"])
        add(s[0], "app suggestion", f"{base}.suggestion", m["suggestion"], m["sourceIDs"])
        add(s[7], "question", f"{base}.supportQuestion", m["supportQuestion"], m["sourceIDs"])
    for t in content["tasks"]:
        ids, base = t["sourceIDs"], f"tasks.{t['id']}"
        for field in ("summary", "whyItMatters", "whatToSay", "whatHappensNext"):
            add(s[1], "sourced claim", f"{base}.{field}", t.get(field), ids)
        order = []
        if t["prerequisites"]:
            order.append("Comes after: " + ", ".join(tasks[p]["shortTitle"] for p in t["prerequisites"] if p in tasks))
        if t["parallelWith"]:
            order.append("Can happen at the same time as: " + ", ".join(tasks[p]["shortTitle"] for p in t["parallelWith"] if p in tasks))
        add(s[1], "sourced claim", f"{base}.prerequisites+parallelWith", ". ".join(order), ids)
        for step in t["whatToDo"]:
            text = step["text"] if isinstance(step, dict) else step
            flag = "PoliTO students only" if isinstance(step, dict) and step.get("poliToOnly") else "everyone on this route"
            # Steps have no IDs; the hash of their text keeps the ID stable when steps are reordered.
            add(s[1], "sourced claim", f"{base}.whatToDo.{short_hash(text)}", text, ids, flag)
    for t in content["tasks"]:
        ids, base = t["sourceIDs"], f"tasks.{t['id']}"
        add(s[2], "sourced claim", f"{base}.costNote", t.get("costNote"), ids)
        for item in t["whatToBring"]:
            ib = f"{base}.whatToBring.{item['id']}"
            need = "optional" if item.get("optional") else "required"
            add(s[2], "sourced claim", f"{ib}.title+detail", item["title"] + (f" ({item['detail']})" if item.get("detail") else ""), ids, need)
            add(s[2], "app suggestion", f"{ib}.ifMissing", item.get("ifMissing"), ids, need)
            add(s[2], "sourced claim", f"{ib}.poliToNote", item.get("poliToNote"), ids, "PoliTO students only")
    for h in content["helpTopics"]:
        ids = [i for tid in h["taskIDs"] for i in tasks.get(tid, {}).get("sourceIDs", [])]
        ids += [i for rid in h["resourceIDs"] for i in resources.get(rid, {}).get("sourceIDs", [])]
        add(s[3], "sourced claim", f"helpTopics.{h['id']}.summary", h["summary"], ids)
    for g in content["glossary"]:
        add(s[3], "sourced claim", f"glossary.{g['id']}.term+plain", f"{g['term']}: {g['plain']}", g["sourceIDs"])
        add(s[3], "sourced claim", f"glossary.{g['id']}.detail", g.get("detail"), g["sourceIDs"])
    for r in content["resources"]:
        ids, base = r["sourceIDs"], f"resources.{r['id']}"
        app = "; ".join([f"provenance: {r['provenance']}", f"contact: {r['contactVerification']}",
                         "PoliTO students only" if r.get("poliToOnly") else "not limited to PoliTO"])
        add(s[4], "sourced claim", f"{base}.name+summary", f"{r['name']}: {r['summary']}", ids, app)
        add(s[4], "sourced claim", f"{base}.whyItHelps", r.get("whyItHelps"), ids, app)
        for offer in r.get("offers", []):
            add(s[4], "sourced claim", f"{base}.offers.{short_hash(offer)}", offer, ids, app)
        add(s[4], "sourced claim", f"{base}.contactNote", r.get("contactNote"), ids, app)
        for c in r["contacts"]:
            add(s[4], "contact", f"{base}.contacts.{c['kind']}:{c['value']}", f"{c['label']}: {c['value']}",
                [c["sourceID"]] if c.get("sourceID") else ids, app)
        for q in r.get("suggestedQuestions", []):
            add(s[7], "question", f"{base}.suggestedQuestions.{short_hash(q)}", q, ids, app)
    for m in content["scopeMessages"]:
        base = f"scopeMessages.{m['reason']}"
        add(s[5], "app guidance", f"{base}.title", m["title"], [])
        add(s[5], "app guidance", f"{base}.body", m["body"], [])
        for sug in m["suggestions"]:
            add(s[5], "app suggestion", f"{base}.suggestions.{short_hash(sug)}", sug, [])
    st = content["story"]
    add(s[5], "app guidance", "story.supportPeopleNote", st.get("supportPeopleNote"), [])
    reh = content["rehearsal"]
    add(s[6], "authored scenario", "rehearsal.setting", reh["setting"], [])
    add(s[6], "authored scenario", "rehearsal.disclaimer", reh["disclaimer"], [])
    for n in reh["nodes"]:
        if n["speaker"] != "student":   # staff and guide lines describe procedure; student lines are honesty-tested
            add(s[6], "authored scenario", f"rehearsal.nodes.{n['id']}.text", n["text"], [])
        add(s[6], "authored scenario", f"rehearsal.nodes.{n['id']}.note", n.get("note"), [])
    for field in ("momentStaffLine", "momentStaffLineEnglish", "bookendTitle", "bookendStaffLine", "bookendNote"):
        add(s[6], "authored scenario", f"story.{field}", st.get(field), [])

    ids = [r["id"] for r in rows]
    dupes = {i for i in ids if ids.count(i) > 1}
    if dupes:
        raise ValueError(f"duplicate row IDs: {sorted(dupes)}")
    return rows


def has_work(row: dict) -> bool:
    return any(row.get(c, "").strip() for c in HUMAN if c != "review_status") or \
        row.get("review_status", NOT_REVIEWED) not in ("", NOT_REVIEWED)


def history(prev: dict, why: str) -> str:
    """The previous review, with who did it and which claim it was about, so nothing is lost."""
    who = prev.get("checked_by") or "unknown reviewer"
    when = prev.get("checked_on") or "undated"
    entry = f"{why} Previous review by {who} on {when}: {prev.get('decision') or 'no decision'} (claim {prev.get('claim_hash', '?')})."
    return " ".join(x for x in (entry, prev.get("notes", "").strip()) if x)


def merge(new_rows: list[dict], old_rows: list[dict]) -> list[dict]:
    old = {r["id"]: r for r in old_rows}
    out = []
    for r in new_rows:
        row = dict(r)
        prev = old.pop(r["id"], None)
        if prev is None or not has_work(prev):
            row.update({c: "" for c in HUMAN}, review_status=NOT_REVIEWED)
        elif prev.get("review_status") == REMOVED:
            # Back in the app: its old review is history, not a check of what is shown now.
            row.update(review_status=REAPPEARED, supporting_passage=prev.get("supporting_passage", ""),
                       checked_by="", checked_on="", decision="", notes=history(prev, "Removed from the app, then restored."))
        elif prev.get("claim_hash") == r["claim_hash"]:
            row.update({c: prev.get(c, "") for c in HUMAN})
        else:
            row.update(review_status=CHANGED, supporting_passage=prev.get("supporting_passage", ""),
                       checked_by="", checked_on="", decision="",
                       notes=history(prev, "Text, applicability or source changed."))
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
