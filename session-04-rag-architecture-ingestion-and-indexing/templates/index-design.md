# Chunking and metadata design

Your session 6 architecture and ADRs start from this file.

| Decision | Choice | Why |
| --- | --- | --- |
| Chunk rule, per document type | <Contracts: by clause, heading kept> | |
| Overlap (if fixed size) | <Not used for contracts> | |
| Metadata fields (at least four) | <source, section, version, effective_date, access_group> | |
| Search mode to start | Hybrid | Measured against the golden set in session 5 |
| Embedding model and dimensions | <deployment name, dimensions> | Changing it means re-embedding everything |
| Filters applied before search | <access_group, effective_date> | |
| Ingestion cost (tokens, from the run log) | | |
