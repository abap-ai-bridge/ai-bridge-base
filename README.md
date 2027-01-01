# ABAP AI Bridge: Tool Base

Lets AI clients use data of an ABAP system through tools, with authorization check and audit for every call. This repository knows no protocol. [ai-bridge-mcp](https://github.com/abap-ai-bridge/ai-bridge-mcp) puts an MCP server on top.

**Status:** in development towards 0.1, not for production. The code comes from the [pilot](https://github.com/abap-ai-bridge/ai-bridge-pilot), where it ran on ABAP Platform 2023. Since December 2026 this repository runs on ABAP Platform 2023 too.

| Package | Content |
| --- | --- |
| `ZAIB_BASE_JSON` | reading and writing JSON and UTF-8 |
| `ZAIB_BASE_CORE` | catalog, authorization, call chain, audit |
| `ZAIB_BASE_CLOUD` | view handler `ZCL_AIB_TOOL_VIEW` for reading tools on CDS views, commit and rollback |
| `ZAIB_BASE_ADMIN` | maintenance app for toolsets, tools, access points and locks (RAP, Fiori elements) |
| `ZAIB_BASE_DEMO` | tool `demo_order_search` on its own demo table with DCL |
| `ZAIB_BASE_SCENARIO` | three [demo scenarios](docs/demo-scenarios.md) for presentations and training, nothing else uses this package |

Target is S/4HANA 2023 (ABAP 7.58) with ABAP for Cloud Development. `JSON` and `CORE` stay in ABAP 7.40 SP08 syntax and `CLOUD` in 7.50 syntax, as the foundation for an edition for systems from 7.50 on. That edition does not exist yet, and nothing has run below 2023.

Data authorization of a view tool comes only from the DCL of its view. **A view without DCL shows everything.** The maintenance app therefore only releases tools on views with `@AccessControl.authorizationCheck: #MANDATORY`: then the system refuses to read the view if the DCL is missing.

## Repositories

| Repository | Content | State, end of December 2026 |
| --- | --- | --- |
| [ai-bridge-base](https://github.com/abap-ai-bridge/ai-bridge-base) | tools, authorization, audit, maintenance app | runs on ABAP Platform 2023, maintenance app not complete |
| [ai-bridge-mcp](https://github.com/abap-ai-bridge/ai-bridge-mcp) | MCP server, start here for your own tool | runs, called from Claude Code |
| [ai-bridge-agent](https://github.com/abap-ai-bridge/ai-bridge-agent) | ABAP calls a language model | runs with Claude, OpenAI not tested |
| [ai-bridge-user-admin](https://github.com/abap-ai-bridge/ai-bridge-user-admin) | tools for test users and roles, not for production | runs |
| [ai-bridge-pilot](https://github.com/abap-ai-bridge/ai-bridge-pilot) | first prototype | replaced by base and mcp, do not install |

Next: complete the maintenance app (texts per language, audit). Later: tools generated from service definitions, writing tools with confirmation, a data filter.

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
4. The user needs `ZAIB_TOOL` for toolset and tool with activity 03. A tool that writes also needs an access point with `MAY_WRITE = 'X'` and its own activity in `ZAIB_TOOL`: 01 for creating, 06 for deleting. MCP clients get every activity except 03 and 01 as destructive and can ask the person first.
5. The user may call an access point `CALLS_PER_MIN` times a minute, 30 if the field is 0.
6. The input must match the input schema of the tool.

`ZAIB_AUDIT` gets a row for every call, also for rejected ones. `REASON` tells why: `1` not assigned, `2` status, `B` locked, `3` writes data at an access point without `MAY_WRITE`, `4` switched off for this process, `5` no authorization, `K` process called from outside or server used as a process, `L` limit, `D` broken definition. The caller only learns about the limit, everything else looks like a tool that does not exist. A list shows exactly the tools that pass steps 1 to 4.

`ZAIB_TOOL_TEXT` holds the description per language. The access point decides the language, so the model sees the same text for every user. `INSTRUCTIONS` of the access point is a text for the model about all its tools. Only users who may use at least one of them get it.

A view tool lists its fields in `ZAIB_TOOL_FIELD`. `ROLE` is `R` for a mandatory filter, `O` for an optional one and empty for output only. `FILTER_KIND` is empty for one value, `R` for a range with the inputs `<name>From` and `<name>To`, `L` for a list of up to 50 values.

## Tools with their own code

A reading tool on a CDS view needs no class, `ZCL_AIB_TOOL_VIEW` serves all of them. Only a tool that does something else needs code:

- **One global class per toolset.** It inherits from `ZCL_AIB_TOOLSET` and redefines `CREATE_TOOL`, which creates the local class that belongs to `SOURCE`.
- **One local class per tool.** It inherits from `ZCL_AIB_TOOL` and redefines `DEFINE` (input, output and their texts) and `RUN` (the work). Input and output are ABAP structures. The superclass builds the JSON schemas, fills the input and writes the output as JSON.

In `ZAIB_TOOL` all tools of a toolset have the same `CLASS_NAME` and a different `SOURCE`. Name the local class like `SOURCE`: `CREATE_ROLE` is `lcl_create_role`.

Limits such as the number of entries, default values and output fields that are left out when empty are settings in `DEFINE`. An example with all of them is [ai-bridge-user-admin](https://github.com/abap-ai-bridge/ai-bridge-user-admin).

Classes that implement `ZIF_AIB_TOOL` and `ZIF_AIB_TOOL_CONFIG` themselves keep working.

## Maintenance app

Step-by-step guide for the people who maintain the settings: [docs/maintenance-app.md](docs/maintenance-app.md).

The app creates and changes toolsets, view tools with their fields, and access points with their toolsets or tools. It also locks and unlocks all three. The unit tests are green on ABAP Platform 2023, access points and locks were also tried there with demo data, and the user interface was checked in the browser. Not tested yet: users with restricted authorizations, and the import with abapGit into a new system. Tool descriptions per language still need a setup class or SE16.

The labels are in English and German, the language of the logon decides. For all other languages the app is in English. Messages of the checks are in English only.

1. Open the service binding `ZUI_AIB_ADMIN_O4` in ADT. After an installation with abapGit choose *Publish* first.
2. Select `Toolset`, `Tool`, `AccessPoint` or `ObjectLock` and choose *Preview*.
3. Create a toolset and release it.
4. Create a tool with toolset, CDS view and description, then *Add Fields of the View*. Give at least one field the role *Mandatory filter*, save and release.
5. Create an access point. A server gets toolsets, a process gets single tools that are switched on. Save and release. The kind cannot be changed after the first save.

A new entry starts as a draft that no client sees. *Release* checks view, access control, fields and mandatory filter. A released tool is checked again with every change. *Add Fields of the View* works only in edit mode, so nobody offers new fields to the AI without having seen them. Only entries in status draft can be deleted, a toolset only without tools and access points, a tool only if no process has it.

| Who may change what | Authorization with activity 02 |
| --- | --- |
| toolsets and their tools | `ZAIB_TOOL` for the toolset |
| access points, including *Offers Writing Tools* | `ZAIB_ACC` for the access point |
| add a toolset or tool to an access point, switch a tool on | `ZAIB_ACC` for the access point and `ZAIB_TOOL` for the toolset |

Locks have their own object `ZAIB_LOCK` for kind and name in upper case, so somebody can lock in an emergency without maintaining anything: activity 03 shows locks, 05 locks, 95 unlocks. *Lock* only accepts names that exist, because a lock with a typing error would do nothing. A lock works from the next call on.

The user only sees what they may maintain. Toolsets, tools and access points are customizing: the app records them in a transport request and changes nothing in a client that is closed for customizing, see [Transport requests](docs/maintenance-app.md#transport-requests). Recording has worked on ABAP Platform 2023, importing such a request into another system has not been tried yet. The behavior definitions of these three objects have `strict` instead of `strict ( 2 )`, because SAP's transport API commits while saving and `strict ( 2 )` forbids that. Locks belong to one system and work at once in every client. `ZCL_AIB_VIEW_SETUP` and the demo setup record nothing.

## Setup by class

For a view tool `ZCL_AIB_VIEW_SETUP` does it in one call and checks the result. One setup class can register any number of tools, see [Your first own tool](https://github.com/abap-ai-bridge/ai-bridge-mcp/blob/main/docs/first-tool.md).

## Installation

Use the [abapgit-installation-kit](https://github.com/brandeis-consulting/abapgit-installation-kit) with `https://github.com/abap-ai-bridge/ai-bridge-base` as entry repository and a root package with language version *ABAP for Cloud Development*, for example `ZAIB`. The objects have the same names as in [ai-bridge-pilot](https://github.com/abap-ai-bridge/ai-bridge-pilot). Uninstall the pilot first, its configuration and audit rows are lost with the tables.

For the demo tool start `ZCL_AIB_DEMO_SETUP` with F9 in ADT. It writes the configuration and four demo orders.

Three larger [demo scenarios](docs/demo-scenarios.md) come with example questions and expected answers: several tools for one question, different answers depending on the authorizations, and a check that explains its result. Start `ZCL_AIB_SCENARIO_SETUP` with F9.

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

GitHub Actions runs both on every push. The maintenance app has its tests in `ZCL_AIB_ADMIN_TEST`, they need the system because of RAP. DCL, client handling and real authorizations can only be tested in the system: `ZCL_AIB_DEMO_ACCESS_TEST` and `ZCL_AIB_SCENARIO_TEST` do it with simulated role authorizations.

## Sales order example

`examples/sales-order` contains a tool on `I_SalesOrder`. It is a template for S/4HANA: an ABAP trial has no `I_SalesOrder`, so it cannot be activated there, and it has not run in an S/4HANA system yet. It is not installed. Create view, DCL and class in ADT, then start `ZCL_AIB_SD_SETUP` with F9.

## License

Apache License 2.0
