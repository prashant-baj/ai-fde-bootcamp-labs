# ai-fde-bootcamp-labs

Hands-on labs for an Azure and Microsoft Foundry based programme on building enterprise AI applications end to end: from a vague request to a working, evaluated, costed solution.

This repository is **reference material**. Clone or download it, read the lab guide for the session, and copy the templates and starter into **your group's project folder**: a local folder on one group member's laptop, kept under local `git`. Group work stays local. Do not push it anywhere, here or to any other remote.

## Sessions

Each session has its own folder:

- **`README.md`**: what the session covers, what you will be able to do, and what you hand in.
- **`workshop/`**: how the workshop runs, step by step, with timings, rules and debrief questions.
- **`templates/`**: the output templates you copy into your group's project folder.
- **`azure-lab/`**: the hands-on Azure lab, with a starter where the lab has code.

| Session | Concepts | Workshop | Azure lab |
| --- | --- | --- | --- |
| [1. Customer discovery and problem framing](session-01-customer-discovery-and-problem-framing/) | The role, the AI solution loop, discovery when the ask is "add AI" | Meet your group and your case | [Readiness: laptop, vLabs sign-in, Azure access](session-01-customer-discovery-and-problem-framing/azure-lab/) |
| 2. Problem decomposition and scoping | Issue trees and problem hypotheses; which tasks deserve an AI model (an LLM or an ML model); value, cost and risk | Talk to your client; three activities: issue tree, task scorecard, brief | None |
| 3. Prompting, tools and a first deployed endpoint | How an LLM behaves, prompts, structured output, tools | One task deployed | Your first deployed endpoint |
| 4. RAG architecture, ingestion and indexing | Retrieval, ingestion, metadata and access, citations | Searchable documents, honest answers | Grounding answers in documents |

Each session folder is published shortly before the session. Sessions without a link are not published yet.

## Before the first session

Clone this repository. In session 1 you run the **[readiness lab](session-01-customer-discovery-and-problem-framing/azure-lab/)**: check your laptop, start your vLabs lab and sign in, and test your Azure access. Its scripts, in `session-01-customer-discovery-and-problem-framing/azure-lab/readiness/`, are the ones you use to sign in at the start of every later session with an Azure lab.

## The stack

- **Models:** Azure OpenAI models deployed in Microsoft Foundry, reached with Microsoft Entra ID. No API keys in code.
- **Code:** Python 3.11 or later for all AI and agent work. .NET is optional for APIs and MCP servers.
- **Retrieval:** Azure AI Search, Azure AI Document Intelligence for scans and tables.
- **Hosting and delivery:** Azure Container Apps, Azure DevOps pipelines, Terraform later in the programme.
- **Agents (from session 7):** LangGraph and the Model Context Protocol (MCP).

## Ground rules for every lab

- **Keyless.** Use `DefaultAzureCredential`. If a key ever appears in a repository, treat it as an incident and rotate it.
- **The model proposes, code disposes.** Numbers, limits and policy checks are computed in code, never generated.
- **Log every model call.** Token counts per call feed your cost model later.
- **Untrusted text is data.** Customer messages and documents are fenced in prompts and never treated as instructions.
- **Ship ugly first.** Deploy the thinnest working slice, then improve it.

## The shared example

Starters and templates use one invented client, **Meridian Freight**, a logistics company whose service head asks for "a GenAI chatbot on our customer inbox". All names and data in this repository are fictitious and for training only. Replace the sample data with your group's case material in your own repository.
