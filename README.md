# ABAP AI Bridge: Tool Base

Lets AI clients use data of an ABAP system through tools, with authorization check and audit for every call. This repository knows no protocol. [ai-bridge-mcp](https://github.com/abap-ai-bridge/ai-bridge-mcp) puts an MCP server on top.

**Status:** in development towards 0.1, not for production. The code comes from the [pilot](https://github.com/abap-ai-bridge/ai-bridge-pilot), where it ran on ABAP Platform 2023. Since December 2026 this repository runs on ABAP Platform 2023 too.

| Package | Content |
| --- | --- |
| `ZAIB_BASE_JSON` | reading and writing JSON and UTF-8 |
| `ZAIB_BASE_CORE` | catalog, authorization, call chain, audit |
| `ZAIB_BASE_CLOUD` | view handler `ZCL_AIB_TOOL_VIEW` for reading tools on CDS views, commit and rollback |

All editions of the bridge use this repository, so it holds only what runs on every release from 7.50 on and in ABAP Cloud. `JSON` and `CORE` stay in ABAP 7.40 SP08 syntax, `CLOUD` in 7.50 syntax. So far everything has run on ABAP Platform 2023 only, other releases and ABAP Cloud are checked with abaplint.

Data authorization of a view tool comes only from the DCL of its view. **A view without DCL shows everything.** The maintenance app therefore only releases tools on views with `@AccessControl.authorizationCheck: #MANDATORY`: then the system refuses to read the view if the DCL is missing.

## Repositories

| Repository | Content | State, January 2027 |
| --- | --- | --- |
| [ai-bridge-base](https://github.com/abap-ai-bridge/ai-bridge-base) | tools, authorization, audit | runs on ABAP Platform 2023 |
| [ai-bridge-mcp](https://github.com/abap-ai-bridge/ai-bridge-mcp) | MCP protocol and server, start here for your own tool | runs, called from Claude Code |
| [ai-bridge-fiori](https://github.com/abap-ai-bridge/ai-bridge-fiori) | maintenance apps and HTTP entry point, from S/4HANA 2023 on | runs, apps not complete |
| [ai-bridge-fiori-onprem](https://github.com/abap-ai-bridge/ai-bridge-fiori-onprem) | addition to the maintenance app: finds service definitions of SAP and those in normal customer packages, on-premise only, from S/4HANA 2023 on | runs on ABAP Platform 2023 |
| [ai-bridge-agent](https://github.com/abap-ai-bridge/ai-bridge-agent) | ABAP calls a language model | runs with Claude, OpenAI not tested |
| [ai-bridge-onprem](https://github.com/abap-ai-bridge/ai-bridge-onprem) | destination and API key for the agent, on-premise only | runs on ABAP Platform 2023 |
| [ai-bridge-legacy](https://github.com/abap-ai-bridge/ai-bridge-legacy) | HTTP entry point and maintenance in SAP GUI, from 7.50 on | never run on an old release |
| [ai-bridge-user-admin](https://github.com/abap-ai-bridge/ai-bridge-user-admin) | tools for test users and roles, not for production | runs |
| [ai-bridge-demo](https://github.com/abap-ai-bridge/ai-bridge-demo) | demos with sample data for presentations and training, not for production | runs |
| [ai-bridge-pilot](https://github.com/abap-ai-bridge/ai-bridge-pilot) | first prototype | replaced by base and mcp, do not install |

For every kind of system one repository describes the whole installation for the [abapgit-installation-kit](https://github.com/brandeis-consulting/abapgit-installation-kit). It holds no code, only the list of the repositories it installs:

| You have | Start with |
| --- | --- |
| S/4HANA from 2023 on | [ai-bridge-s4-install](https://github.com/abap-ai-bridge/ai-bridge-s4-install) |
| an older system from 7.50 on | [ai-bridge-legacy-install](https://github.com/abap-ai-bridge/ai-bridge-legacy-install), never run on such a system yet |
| ABAP Cloud (BTP, Public Cloud), or only ABAP Cloud allowed | [ai-bridge-cloud-install](https://github.com/abap-ai-bridge/ai-bridge-cloud-install), not tested. The agent cannot call a model there yet |

For a sandbox or training system from 2023 on, [ai-bridge-demo-install](https://github.com/abap-ai-bridge/ai-bridge-demo-install) adds the demos afterwards.

Next: complete the maintenance app (texts per language, audit). Later: confirmation of writing tools, a data filter.

## Servers and processes

`KIND` of an access point decides who uses it:

| `KIND` | Meaning | Tools come from |
| --- | --- | --- |
| empty | server, an MCP client calls in | all tools of its toolsets (`ZAIB_ACC_TOOLSET`) |
| `P` | process, ABAP calls a language model and runs the tools itself, see `ai-bridge-agent` | single tools (`ZAIB_ACC_TOOL`) |

A process cannot be reached from outside and a server cannot be used as a process. In `ZAIB_ACC_TOOL` a process only gets tools with `ENABLED = 'X'`. `MANDATORY = 'X'` marks a tool without which the process must not start. Processes only read for now: nobody would confirm a change.

## What a call goes through

1. The tool must be assigned to the access point through a toolset, or directly if it is a process (`ZAIB_ACCESS`, `ZAIB_ACC_TOOL`, `ZAIB_ACC_TOOLSET`, `ZAIB_TOOLSET`, `ZAIB_TOOL`).
2. Access point, toolset and tool must have status `R` (released) or `P` (deprecated, still works). `D` is a draft, `X` is removed.
3. None of the three may be locked. A row in `ZAIB_LOCK` locks at once, deleting it unlocks: `OBJECT_KIND` is `A`, `S` or `T`.
4. The user needs `ZAIB_TOOL` for toolset and tool with activity 03. A tool that writes also needs an access point with `MAY_WRITE = 'X'` and its own activity in `ZAIB_TOOL`: 01 for creating, 23 for changing, 16 for business steps such as a release, 06 for deleting. Activity 02 is not one of them, it is the right to maintain the toolset. MCP clients get every activity except 03 and 01 as destructive and can ask the person first.
5. The user may call an access point `CALLS_PER_MIN` times a minute, 30 if the field is 0.
6. The input must match the input schema of the tool.
7. The data of a writing tool is saved before the client hears of a success. If the save fails, everything is discarded, and client and audit get the reason. The end of the audit entry follows with its own commit: an entry without an end means that the call broke off, and the data may have been saved.

`ZAIB_AUDIT` gets a row for every call, also for rejected ones. `REASON` tells why: `1` not assigned, `2` status, `B` locked, `3` writes data at an access point without `MAY_WRITE`, `4` switched off for this process, `5` no authorization, `K` process called from outside or server used as a process, `L` limit, `D` broken definition. The caller only learns about the limit, everything else looks like a tool that does not exist. A list shows exactly the tools that pass steps 1 to 4.

`ZAIB_TOOL_TEXT` holds the description per language. The access point decides the language, so the model sees the same text for every user. `INSTRUCTIONS` of the access point is a text for the model about all its tools. Only users who may use at least one of them get it.

A view tool lists its fields in `ZAIB_TOOL_FIELD`. `ROLE` is `R` for a mandatory filter, `O` for an optional one and empty for output only. `FILTER_KIND` is empty for one value, `R` for a range with the inputs `<name>From` and `<name>To`, `L` for a list of up to 50 values.

## Tools with their own code

A reading tool on a CDS view needs no class, `ZCL_AIB_TOOL_VIEW` serves all of them. Only a tool that does something else needs code:

- **One global class per toolset.** It inherits from `ZCL_AIB_TOOLSET` and redefines `CREATE_TOOL`, which creates the local class that belongs to `SOURCE`.
- **One local class per tool.** It inherits from `ZCL_AIB_TOOL` and redefines `DEFINE` (input, output and their texts) and `RUN` (the work). Input and output are ABAP structures. The superclass builds the JSON schemas, fills the input and writes the output as JSON.

In `ZAIB_TOOL` all tools of a toolset have the same `CLASS_NAME` and a different `SOURCE`. Name the local class like `SOURCE`: `CREATE_ROLE` is `lcl_create_role`.

Limits such as the number of entries, default values and output fields that are left out when empty are settings in `DEFINE`. An example with all of them is [ai-bridge-user-admin](https://github.com/abap-ai-bridge/ai-bridge-user-admin).

A writing tool can also redefine `AFTER_SAVE`, for example to return a number that is assigned only while saving. Tools on RAP business objects have their own superclass in [ai-bridge-fiori](https://github.com/abap-ai-bridge/ai-bridge-fiori#writing-tools-on-rap-business-objects), because RAP is not available on all releases.

Classes that implement `ZIF_AIB_TOOL` and `ZIF_AIB_TOOL_CONFIG` themselves keep working.

## Maintenance app

The app for toolsets, tools, access points and locks needs release 2023 and is in [ai-bridge-fiori](https://github.com/abap-ai-bridge/ai-bridge-fiori#app-for-tools-and-access-points).

## Setup by class

For a view tool `ZCL_AIB_VIEW_SETUP` does it in one call and checks the result. One setup class can register any number of tools, see [Your first own tool](https://github.com/abap-ai-bridge/ai-bridge-mcp/blob/main/docs/first-tool.md).

## Installation

Start with the repository for your system in the [table above](#repositories). Alone this repository has no entry point for clients and no maintenance app. The objects have the same names as in [ai-bridge-pilot](https://github.com/abap-ai-bridge/ai-bridge-pilot). Uninstall the pilot first, its configuration and audit rows are lost with the tables.

Demos with sample data are in their own repository, [ai-bridge-demo](https://github.com/abap-ai-bridge/ai-bridge-demo). **If your system still has them from an older version of this repository** (packages `ZAIB_BASE_DEMO` and `ZAIB_BASE_SCENARIO`), [move them](https://github.com/abap-ai-bridge/ai-bridge-demo#move-from-the-product) before the next pull, otherwise abapGit offers to delete them.

**Update from a version before this change:** package `ZAIB_BASE_ADMIN` is in ai-bridge-fiori now. [Move it](https://github.com/abap-ai-bridge/ai-bridge-fiori#move-from-the-older-repositories) before the next pull, otherwise abapGit offers to delete the maintenance app.

## Conventions

- Tables, authorization objects and packages start with `ZAIB_`, CDS views with `ZI_AIB_`, `ZR_AIB_` or `ZC_AIB_`, classes with `ZCL_AIB_`, interfaces with `ZIF_AIB_`, exceptions with `ZCX_AIB_`.
- Variables, parameters and attributes have no prefixes. Everything is in English. abapGit folder logic is `FULL`.

## Development

Needs Node.js 24, no SAP system:

```
npm ci
npm run lint   # package dependencies, ABAP Cloud, then the shared packages against 7.40 SP08 and 7.50
npm run unit   # ABAP Unit tests, transpiled to JavaScript, with SQLite
```

GitHub Actions runs both on every push. DCL, client handling and real authorizations can only be tested in the system: `ZCL_AIB_TOOL_VIEW_TEST` in ai-bridge-fiori does it with simulated role authorizations.

## License

Apache License 2.0
