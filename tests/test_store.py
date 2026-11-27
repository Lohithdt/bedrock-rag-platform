from pathlib import Path

from app.store import Chunk, VectorStore, chunk_text


def test_chunking_overlaps_and_ids():
    text = ("para one. " * 60) + "\n\n" + ("para two. " * 60)
    chunks = chunk_text(text, "doc.md", size=400, overlap=50)
    assert len(chunks) >= 2
    assert chunks[0].id == "doc.md#0"
    assert all(c.source == "doc.md" for c in chunks)


def test_empty_text_yields_no_chunks():
    assert chunk_text("   ", "x.md") == []


def test_search_ranks_most_similar_first():
    s = VectorStore()
    s.add([Chunk("a", "a.md", "alpha"), Chunk("b", "b.md", "beta")], [[1, 0, 0], [0, 1, 0]])
    hits = s.search([0.9, 0.1, 0], k=2)
    assert hits[0][0].id == "a"
    assert hits[0][1] > hits[1][1]


def test_save_and_load_roundtrip(tmp_path: Path):
    s = VectorStore()
    s.add([Chunk("a", "a.md", "alpha")], [[1.0, 0.0]])
    s.save(tmp_path / "idx")
    loaded = VectorStore.load(tmp_path / "idx")
    assert len(loaded) == 1
    assert loaded.search([1.0, 0.0], k=1)[0][0].text == "alpha"
