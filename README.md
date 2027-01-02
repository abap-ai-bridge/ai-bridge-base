# ABAP AI Bridge: Tool Base

Lets AI clients use data of an ABAP system through tools, with authorization check and audit for every call. This repository knows no protocol. [ai-bridge-mcp](https://github.com/abap-ai-bridge/ai-bridge-mcp) puts an MCP server on top.

**Status:** in development towards 0.1, not for production. The code comes from the [pilot](https://github.com/abap-ai-bridge/ai-bridge-pilot), where it ran on ABAP Platform 2023. Since December 2026 this repository runs on ABAP Platform 2023 too.

| Package | Content |
| --- | --- |
| `ZAIB_BASE_JSON` | reading and writing JSON and UTF-8 |
| `ZAIB_BASE_CORE` | catalog, authorization, call chain, audit |
| `ZAIB_BASE_CLOUD` | view handler `ZCL_AIB_TOOL_VIEW` for reading tools on CDS views, superclasses for own tools, glue for mcp2, commit and rollback |

All editions of the bridge use this repository, so it holds only what runs on every release from 7.50 on and in ABAP Cloud. `JSON` and `CORE` stay in ABAP 7.40 SP08 syntax, `CLOUD` in 7.50 syntax. So far everything has run on ABAP Platform 2023 only, other releases and ABAP Cloud are checked with abaplint.

Data authorization of a view tool comes only from the DCL of its view. **A view without DCL shows everything.** The maintenance app therefore only releases tools on views with `@AccessControl.authorizationCheck: #MANDATORY`: then the system refuses to read the view if the DCL is missing.

## Repositories

All repositories, what is tested and what comes next: [ABAP AI Bridge](https://github.com/abap-ai-bridge/ai-bridge#all-repositories). It also tells you [which edition your system needs](https://github.com/abap-ai-bridge/ai-bridge#which-edition-do-you-need).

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
7. A writing tool runs only after a person has agreed, if the client can ask. See [Confirmation before a change](#confirmation-before-a-change).
8. The data of a writing tool is saved before the client hears of a success. If the save fails, everything is discarded, and client and audit get the reason. The end of the audit entry follows with its own commit: an entry without an end means that the call broke off, and the data may have been saved.

`ZAIB_AUDIT` gets a row for every call, also for rejected ones, unless the [log](#how-much-is-logged) is set lower. `REASON` tells why: `1` not assigned, `2` status, `B` locked, `3` writes data at an access point without `MAY_WRITE`, `4` switched off for this process, `5` no authorization, `K` process called from outside or server used as a process, `L` limit, `D` broken definition, `P` the toolset demands [data protection](#data-protection), but the tool or the caller does not support it, `C` a person must confirm the tool, but the client cannot ask. `OUTCOME` is `S` success, `B` refused by the input or the business logic, `N` not available, `L` limit, `X` internal error, `Q` a person was asked, `C` the person did not agree and `T` the call goes on [in the background](#long-calls-in-the-background). The caller only learns about the limit and the missing confirmation, everything else looks like a tool that does not exist. A list shows exactly the tools that pass steps 1 to 4.

`ZAIB_TOOL_TEXT` holds the description per language. The access point decides the language, so the model sees the same text for every user. `INSTRUCTIONS` of the access point is a text for the model about all its tools. Only users who may use at least one of them get it.

A view tool lists its fields in `ZAIB_TOOL_FIELD`. `ROLE` is `R` for a mandatory filter, `O` for an optional one and empty for output only. `FILTER_KIND` is empty for one value, `R` for a range with the inputs `<name>From` and `<name>To`, `L` for a list of up to 50 values.

## Confirmation before a change

Before a writing tool runs, the person in front of the AI client is asked, for example "Release order 4711 over 12,000 EUR?". Nothing has changed until they agree. `CONFIRMATION` in `ZAIB_TOOL` decides:

| Value | Meaning |
| --- | --- |
| empty | The person is asked if the client can show a question. Otherwise the tool runs without it |
| `M` mandatory | The person is always asked. A client that cannot show a question cannot use the tool |
| `A` in SAP | The person always agrees on a page of the SAP system, see below. Works with every client |
| `N` never | Nobody is asked |

Set `M` or `A` for everything that deletes data or cannot be undone, such as a release.

- The answer is valid for ten minutes, for one call, for the same user and the same input. If the text of the question is different by then, because somebody changed the order in the meantime, the person is asked again.
- By default the question shows the name and description of the tool and the input. A tool with its own code can ask a better one: redefine `DESCRIBE` in a subclass of `ZCL_AIB_TOOL`. It can also refuse a call that makes no sense, before anybody is asked.
- `ZAIB_AUDIT` gets one row for the question and one for the call with the answer. Both count for the limit of calls per minute.

This protects against mistakes of the model, not against a manipulated client: SAP cannot see who pressed the button. Some clients can also be set to agree automatically.

**Approval in SAP (`A`):** the client gets a link to a page of the SAP system instead of a question. The person logs on there as the same SAP user, reads the question and agrees or declines. Then the AI repeats the call, and only now the tool runs. What the client says about the answer does not count.

- The link works for one hour and only for the user who made the call. It contains a number, no data. The agreement counts once, for the same input and the same text of the question.
- The person must be able to open the SAP system in the browser. That is not the case for somebody at home without VPN, for example.
- A client that knows the SAP password of the person could open the page itself. A client behind [ai-bridge-edge](https://github.com/abap-ai-bridge/ai-bridge-edge) cannot: it has no sign-in to SAP, and the edge does not pass on this page.

The open questions are in table `ZAIB_QUESTION`, without their text. Only for an approval in SAP the text is saved, because the page shows it. Each new question deletes the expired ones of the same user, each new approval those of all users.

**Not tested yet:** a question or a link in a real MCP client, and this function on a release before 2023.

## Long calls in the background

With `RUN_MODE` = `B` in `ZAIB_TOOL` a call runs in the background, if the client can ask for the result later (tasks in MCP, for example Claude Code). All other clients wait for the answer as before. Set it for tools that often run longer than a minute, because many clients, proxies and the HTTP server of SAP give up at some point.

- The client gets a number at once and then asks every few seconds whether the call is finished. That does not count for the limit of calls per minute.
- The call runs as the same SAP user. All checks run again when it begins, and once more when the result is fetched: if the tool is locked in the meantime, there is no result.
- A question to the person comes first, before the call goes into the background.
- A call that has not begun yet can be cancelled. One that is running goes on, and a change is saved.
- `ZAIB_AUDIT` gets one row with outcome `T` when the client gets the number, and one for the run itself.
- `ZAIB_TASK` holds the input until the call begins, and the result for 24 hours after the start. Only the same user can fetch it, and the next new task deletes the old ones.
- If a run breaks off with a dump, nobody notices at first. After 30 minutes the AI hears that there is probably no result any more, that it is not known whether something was changed, and that it has to check before it repeats the call. Look into `ST22` and `ZAIB_AUDIT`. So this is only for calls that take less than 30 minutes. A call that did not even start by then never runs.

The entry point brings the way into the background along: `ZIF_AIB_TASK_STARTER`, an optional parameter of `ZCL_AIB_INVOKER`.

**Not tested yet** in an SAP system and with a real client.

## Results as a table in the chat

With `RESULT_VIEW` = `T` in `ZAIB_TOOL`, a client that can show pages in the chat (MCP Apps, for example Claude Desktop and claude.ai) shows the result of the tool as a table that the person can sort and search. Empty means: no table, only the answer of the model. The model gets the same data in both cases.

Set it for tools whose result the person wants to see, such as a list of open orders. A table appears for every call, so leave it empty for tools that the model only uses in between.

## Skills

A skill is an instruction for the model: which tools it uses for one kind of work, in which order, and what it must watch out for. The AI client loads it only when it needs it, so a skill may be longer than the description of a tool.

A skill is a row in `ZAIB_SKILL` with a name such as `check-late-orders`, the toolset it belongs to, a status, a description by which the model chooses it, and the text in Markdown. The header of the file `SKILL.md` is made from name and description.

- Only users who can use at least one tool of the toolset at the access point get the skill. A lock, a missing role or a draft hides it like the tools.
- A skill grants nothing. Every call it leads to goes through the same checks as any other call.
- Everyone who may use the toolset can read the text, so leave out secrets and personal data. Reading a skill is not in `ZAIB_AUDIT`, only the calls are.
- A skill has one file so far, without further documents or scripts.

`ZCL_AIB_SKILLS` reads the skills for the protocol and checks them for the maintenance.

**Not tested yet:** skills in an SAP system and in a real MCP client.

## How much is logged

Every access point and every toolset has two settings:

- `LOG_SAP` is for `ZAIB_AUDIT`.
- `LOG_EDGE` is for an MCP server in front of SAP, the [edge](https://github.com/abap-ai-bridge/ai-bridge-edge). It gets the value with the list of tools and applies it to its own log.

| Value | What the log gets |
| --- | --- |
| `F` full | every call with its arguments |
| `S` short | every call without the arguments |
| `N` none | only refused, failed and writing calls, without the arguments |
| empty | at an access point: the toolset decides. At a toolset: full, for `LOG_EDGE` the setting of the edge |

The access point wins over the toolset. The data that a tool returns is never logged. The message of a failed call stays in the log even at `S` and `N` and can name a value from the arguments.

At `N` a reading tool that ends in a short dump leaves no row, only the dump. The limit of calls per minute does not need the log and works at every level. These settings do not change what `ai-bridge-agent` stores about its own runs.

## Data protection

A toolset can keep real values away from the language model. Switch it on with `IS_PROTECTED` in `ZAIB_TOOLSET`, it is off by default and nothing changes without it. It has been tested on ABAP Platform 2023, but not with a real model yet.

The model then works with placeholders such as `CUSTOMER_K7M2QX`. It can pass them to other tools with data protection, where they become the real value again. The person gets an answer with the real values, and `ZAIB_AUDIT` has them too.

`PROTECTION` in `ZAIB_TOOL_FIELD` decides for every field what the model sees:

| Value | The model sees | For example |
| --- | --- | --- |
| `C` clear text | the real value | status, currency, material group |
| `P` placeholder | `<PROTECTION_TYPE>_` and six random characters. The same value of the same type always gets the same placeholder within a run | customer number |
| `N` name | nothing. The person sees the name next to the value of the placeholder with the same `PROTECTION_TYPE` | customer name |
| `R` roughly | year and month of a date, the first two characters of a text, a number rounded down to its first two digits and at least to tens: 128500 becomes 120000, 99.50 becomes 90 | order date, amount, postal code |
| `X` hidden | nothing | phone number |
| empty | not decided, the tool is not offered | |

- `PROTECTION_TYPE` consists of A to Z and 0 to 9. Use the same type for the same thing in all tools, otherwise the result of one tool cannot be the input of the next one.
- A filter on a field with `P` takes placeholders, but no range. Filters on fields with `N`, `R` and `X` disappear, because a hidden value could be found out with them. A mandatory filter must be `C` or `P`.
- Rows are sorted by what the model sees and not by the real values, otherwise the order would say something about them.
- Only view tools support it, and own tools that implement `ZIF_AIB_PROTECTED_TOOL`. All other tools and all writing tools of the toolset are not offered.
- Only `ai-bridge-agent` keeps placeholders so far. **MCP clients do not see the tools of a toolset with data protection.**
- Data protection can only be switched on if every released tool of the toolset is complete.

What it does not do: placeholders are pseudonyms, not anonymous data, because amounts and dates can still give somebody away. At `R` a round number stays as it is, but the model knows that it is rounded. Numbers below 10 become 0, so use `C` or `X` for prices and quantities of that size. A tool without data protection in the same process shows the same data in clear text. The model can still try out real values that it knows as filters.

## Tools with their own code

A reading tool on a CDS view needs no class, `ZCL_AIB_TOOL_VIEW` serves all of them. Only a tool that does something else needs code:

- **One global class per toolset.** It inherits from `ZCL_AIB_TOOLSET` and redefines `CREATE_TOOL`, which creates the local class that belongs to `SOURCE`.
- **One local class per tool.** It inherits from `ZCL_AIB_TOOL` and redefines `DEFINE` (input, output and their texts) and `RUN` (the work). Input and output are ABAP structures. The superclass builds the JSON schemas, fills the input and writes the output as JSON.

In `ZAIB_TOOL` all tools of a toolset have the same `CLASS_NAME` and a different `SOURCE`. Name the local class like `SOURCE`: `CREATE_ROLE` is `lcl_create_role`.

Limits such as the number of entries, default values and output fields that are left out when empty are settings in `DEFINE`. An example with all of them is [ai-bridge-user-admin](https://github.com/abap-ai-bridge/ai-bridge-user-admin).

A writing tool can also redefine `DESCRIBE`, the [question to the person](#confirmation-before-a-change), and `AFTER_SAVE`, for example to return a number that is assigned only while saving. Tools on RAP business objects have their own superclass in [ai-bridge-fiori](https://github.com/abap-ai-bridge/ai-bridge-fiori#writing-tools-on-rap-business-objects), because RAP is not available on all releases.

Classes that implement `ZIF_AIB_TOOL` and `ZIF_AIB_TOOL_CONFIG` themselves keep working.

Servers built with the open source library [mcp2](https://github.com/abap-ai/mcp2) can stay as they are, see [Use existing servers built with mcp2](docs/mcp2.md).

## Maintenance app

The app for toolsets, tools, access points and locks needs release 2023 and is in [ai-bridge-fiori](https://github.com/abap-ai-bridge/ai-bridge-fiori#app-for-tools-and-access-points).

## Setup by class

For a view tool `ZCL_AIB_VIEW_SETUP` does it in one call and checks the result. One setup class can register any number of tools, see [Your first own tool](https://github.com/abap-ai-bridge/ai-bridge-mcp/blob/main/docs/first-tool.md).

## Installation

Start with the [installation repository for your system](https://github.com/abap-ai-bridge/ai-bridge#which-edition-do-you-need). Alone this repository has no entry point for clients and no maintenance app. The objects have the same names as in [ai-bridge-pilot](https://github.com/abap-ai-bridge/ai-bridge-pilot). Uninstall the pilot first, its configuration and audit rows are lost with the tables.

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
