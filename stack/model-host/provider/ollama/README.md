# Ollama Provider

This provider runs Ollama in a container named `model-host` by default. It is
available to services on the shared Docker network at
`http://model-host:11434` and is not published to the host. Model data is
stored in the `${STACK_NAME}-ollama-data` Docker volume. The default
`.env.example` selects `OLLAMA_PROVIDER=container`; set it to `native` to use
Ollama running on the host instead.

The model is configured by `OLLAMA_MODEL` in `.env` and downloaded the first
time the containerized provider starts. See the [AI Engineering guide](../../../../README.md#ai-engineering)
for setup details.
