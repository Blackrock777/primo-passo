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

    def test_every_content_field_is_classified_exactly_once(self):
        for kind, items in sr.entities(CONTENT).items():
            policy = sr.FIELD_POLICY[kind]
            self.assertFalse(policy["covered"] & set(policy["excluded"]), kind)
            fields = set().union(*(set(i) for i in items)) if items else set()
            self.assertEqual(fields, policy["covered"] | set(policy["excluded"]), kind)

    def test_every_covered_text_field_produces_rows(self):
        ids = {r["id"] for r in sr.inventory(CONTENT)}
        fingerprint_only = {"optional", "poliToOnly", "provenance", "contactVerification", "sourceIDs", "sourceID",
                            "kind", "label", "value", "taskIDs", "resourceIDs", "nodes", "contacts", "whatToBring",
                            "nextMoves", "term", "name"}
        for kind, policy in sr.FIELD_POLICY.items():
            for field in policy["covered"] - fingerprint_only:
                self.assertTrue(any(f".{field}" in i or f"+{field}" in i for i in ids), f"{kind}.{field}")

    def edit_and_rerun(self, change):
        changed = copy.deepcopy(CONTENT)
        change(changed)
        self.content.write_text(json.dumps(changed))
        sr.run(self.content, self.sheet)

    def test_a_scope_change_asks_for_a_recheck(self):
        sr.run(self.content, self.sheet)
        key = "story.nextMoves.submitted.sourcedNote"
        self.review(key)
        def change(c):
            sid = c["story"]["nextMoves"]["submitted"]["sourceIDs"][0]
            next(s for s in c["sources"] if s["id"] == sid)["scope"] += " (narrowed)"
        self.edit_and_rerun(change)
        self.assertEqual(self.rows()[key]["review_status"], sr.CHANGED)

    def test_an_optional_flag_change_asks_for_a_recheck(self):
        sr.run(self.content, self.sheet)
        task = CONTENT["tasks"][0]
        item = task["whatToBring"][0]
        key = f"tasks.{task['id']}.whatToBring.{item['id']}.title+detail"
        self.review(key)
        self.edit_and_rerun(lambda c: c["tasks"][0]["whatToBring"][0].update(optional=not item.get("optional")))
        r = self.rows()[key]
        self.assertEqual(r["review_status"], sr.CHANGED)
        self.assertIn(r["applicability"], ("optional", "required"))

    def test_a_restored_row_is_rechecked_with_history(self):
        sr.run(self.content, self.sheet)
        key = "story.nextMoves.unsure.sourcedNote"
        self.review(key, decision="keep")
        self.edit_and_rerun(lambda c: c["story"]["nextMoves"].pop("unsure"))
        self.assertEqual(self.rows()[key]["review_status"], sr.REMOVED)
        self.edit_and_rerun(lambda c: None)                    # identical content restored
        r = self.rows()[key]
        self.assertEqual(r["review_status"], sr.REAPPEARED)
        self.assertIn("Previous review by Kapil on 2027-01-10: keep", r["notes"])
        self.assertEqual(r["supporting_passage"], "quoted passage")

    def test_a_change_keeps_the_reviewers_name_in_history(self):
        sr.run(self.content, self.sheet)
        key = "story.nextMoves.submitted.sourcedNote"
        self.review(key)
        self.edit_and_rerun(lambda c: c["story"]["nextMoves"]["submitted"].update(sourcedNote="Changed."))
        self.assertIn("Previous review by Kapil", self.rows()[key]["notes"])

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
        self.assertIn("Previous review by Kapil on 2027-01-10: keep", r["notes"])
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
