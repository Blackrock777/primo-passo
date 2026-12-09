"""Merge-rule tests for tools/source_review.py. Run: python3 -I tools/test_source_review.py"""
import copy, json, pathlib, sys, tempfile, unittest
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import source_review as sr

CONTENT = json.loads(sr.CONTENT.read_text())


class Merge(unittest.TestCase):
    def setUp(self):
        self.dir = pathlib.Path(tempfile.mkdtemp())
        self.content = self.dir / "content.json"
        self.sheet = self.dir / "review.csv"
        self.content.write_text(json.dumps(CONTENT))

    def rows(self):
        return {r["id"]: r for r in sr.read(self.sheet)}

    def review(self, row_id, decision="keep"):
        rows = sr.read(self.sheet)
        for r in rows:
            if r["id"] == row_id:
                r.update(review_status="reviewed", supporting_passage="quoted passage",
                         checked_by="Kapil", checked_on="2027-01-10", decision=decision)
        sr.write(self.sheet, rows)

    def test_ids_are_unique_and_include_every_contact(self):
        rows = sr.inventory(CONTENT)
        self.assertEqual(len(rows), len({r["id"] for r in rows}))
        contacts = sum(len(r["contacts"]) for r in CONTENT["resources"])
        self.assertEqual(contacts, sum(1 for r in rows if r["kind"] == "contact"))

    def test_coverage_includes_what_codex_listed(self):
        ids = {r["id"] for r in sr.inventory(CONTENT)}
        for prefix in (".ifMissing", "glossary.", ".whyItHelps", ".offers.", ".contactNote",
                       "scopeMessages.", "rehearsal.start.text"):
            self.assertTrue(any(prefix in i for i in ids), prefix)

    def test_a_second_run_keeps_unchanged_reviews(self):
        sr.run(self.content, self.sheet)
        key = "story.nextMoves.submitted.sourcedNote"
        self.review(key)
        sr.run(self.content, self.sheet)
        r = self.rows()[key]
        self.assertEqual((r["review_status"], r["decision"], r["checked_on"], r["supporting_passage"]),
                         ("reviewed", "keep", "2027-01-10", "quoted passage"))

    def test_a_changed_claim_is_flagged_and_history_kept(self):
        sr.run(self.content, self.sheet)
        key = "story.nextMoves.submitted.sourcedNote"
        self.review(key)
        changed = copy.deepcopy(CONTENT)
        changed["story"]["nextMoves"]["submitted"]["sourcedNote"] += " Changed."
        self.content.write_text(json.dumps(changed))
        sr.run(self.content, self.sheet)
        r = self.rows()[key]
        self.assertEqual(r["review_status"], sr.CHANGED)
        self.assertEqual((r["decision"], r["checked_on"]), ("", ""))
        self.assertIn("Previous decision (2027-01-10): keep", r["notes"])
        self.assertEqual(r["supporting_passage"], "quoted passage")

    def test_a_changed_source_url_also_counts_as_changed(self):
        sr.run(self.content, self.sheet)
        key = "story.nextMoves.submitted.sourcedNote"
        self.review(key)
        changed = copy.deepcopy(CONTENT)
        changed["sources"][0]["url"] += "?moved"
        changed["story"]["nextMoves"]["submitted"]["sourceIDs"] = [changed["sources"][0]["id"]]
        self.content.write_text(json.dumps(changed))
        sr.run(self.content, self.sheet)
        self.assertEqual(self.rows()[key]["review_status"], sr.CHANGED)

    def test_removed_rows_with_work_are_kept(self):
        sr.run(self.content, self.sheet)
        key = "story.nextMoves.unsure.sourcedNote"
        self.review(key, decision="reword")
        changed = copy.deepcopy(CONTENT)
        del changed["story"]["nextMoves"]["unsure"]
        self.content.write_text(json.dumps(changed))
        sr.run(self.content, self.sheet)
        r = self.rows()[key]
        self.assertEqual((r["review_status"], r["decision"]), (sr.REMOVED, "reword"))
        self.assertNotIn("story.nextMoves.unsure.suggestion", self.rows())   # untouched rows are dropped

    def test_the_script_never_marks_anything_reviewed(self):
        counts = sr.run(self.content, self.sheet)
        self.assertEqual(set(counts), {sr.NOT_REVIEWED})


if __name__ == "__main__":
    unittest.main(verbosity=1)
