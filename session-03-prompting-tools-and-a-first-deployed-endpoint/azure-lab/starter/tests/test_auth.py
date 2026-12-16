"""The client is keyless unless the temporary session 3 key is set."""
import importlib


def _client(monkeypatch, key):
    monkeypatch.setenv("AZURE_OPENAI_ENDPOINT", "https://example.openai.azure.com")
    monkeypatch.setenv("AZURE_OPENAI_CHAT_DEPLOYMENT", "chat")
    if key is None:
        monkeypatch.delenv("AZURE_OPENAI_API_KEY", raising=False)
    else:
        monkeypatch.setenv("AZURE_OPENAI_API_KEY", key)
    from app import config, llm
    importlib.reload(config)
    importlib.reload(llm)
    return llm.get_client()


def test_key_is_used_when_set(monkeypatch):
    assert _client(monkeypatch, "test-key").api_key == "test-key"


def test_placeholder_key_is_ignored(monkeypatch):
    client = _client(monkeypatch, "<key1 of your Azure OpenAI resource>")
    assert client.api_key != "<key1 of your Azure OpenAI resource>"
