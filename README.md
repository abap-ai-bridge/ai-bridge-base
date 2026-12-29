# ABAP AI Bridge: Tool Base

Lets AI clients use data of an ABAP system through tools, with authorization check and audit for every call. This repository knows no protocol. [ai-bridge-mcp](https://github.com/abap-ai-bridge/ai-bridge-mcp) puts an MCP server on top.

**Status:** in development towards 0.1, not for production. The code comes from the [pilot](https://github.com/abap-ai-bridge/ai-bridge-pilot), where it ran on ABAP Platform 2023. This repository itself has not been installed in a system yet.

| Package | Content |
| --- | --- |
| `ZAIB_BASE_JSON` | reading and writing JSON and UTF-8 |
| `ZAIB_BASE_CORE` | catalog, authorization, call chain, audit |
| `ZAIB_BASE_CLOUD` | view handler `ZCL_AIB_TOOL_VIEW` for reading tools on CDS views, commit and rollback |
| `ZAIB_BASE_DEMO` | tool `demo_order_search` on its own demo table with DCL |

Target is S/4HANA 2023 (ABAP 7.58) with ABAP for Cloud Development. `JSON` and `CORE` stay in ABAP 7.40 SP08 syntax as the foundation for a later legacy package.

Data authorization of a view tool comes only from the DCL of its view. **A view without DCL shows everything.**

## Planned for 0.1

Toolset and access point as objects of their own, immediate lock, rate limit, descriptions per language. Only reading tools. Writing tools and processes for outbound calls come with version 2.

## Installation

Use the [abapgit-installation-kit](https://github.com/brandeis-consulting/abapgit-installation-kit) with `https://github.com/abap-ai-bridge/ai-bridge-base` as entry repository and a root package with language version *ABAP for Cloud Development*, for example `ZAIB`. The objects have the same names as in [ai-bridge-pilot](https://github.com/abap-ai-bridge/ai-bridge-pilot). Uninstall the pilot first, its configuration and audit rows are lost with the tables.

For the demo tool start `ZCL_AIB_DEMO_SETUP` with F9 in ADT. It writes the configuration and four demo orders.

## Conventions

- Tables, authorization objects and packages start with `ZAIB_`, CDS views with `ZI_AIB_`, `ZR_AIB_` or `ZC_AIB_`, classes with `ZCL_AIB_`, interfaces with `ZIF_AIB_`, exceptions with `ZCX_AIB_`.
- Variables, parameters and attributes have no prefixes. Everything is in English. abapGit folder logic is `FULL`.

## Development

Needs Node.js 24, no SAP system:

```
npm ci
npm run lint   # package dependencies, ABAP Cloud, then the shared packages against 7.40 SP08
npm run unit   # ABAP Unit tests, transpiled to JavaScript, with SQLite
```

GitHub Actions runs both on every push. DCL, client handling and real authorizations can only be tested in the system: `ZCL_AIB_DEMO_ACCESS_TEST` does it with simulated role authorizations.

## Sales order example

`examples/sales-order` contains a tool on `I_SalesOrder`. It runs only on S/4HANA and is not installed. Create view, DCL and class in ADT, then start `ZCL_AIB_SD_SETUP` with F9.

## License

Apache License 2.0
