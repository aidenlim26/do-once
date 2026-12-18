import pytest


@pytest.fixture(autouse=True)
def isolated(tmp_path, monkeypatch):
    monkeypatch.setenv("DOONCE_TEST_DIR", str(tmp_path / "test store"))
    monkeypatch.setenv("DOONCE_CLIENT", "test")
    monkeypatch.setenv("HOME", str(tmp_path / "home"))
