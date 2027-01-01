# Use existing servers built with mcp2

You have MCP servers in ABAP that are built with the open source library [mcp2](https://github.com/abap-ai/mcp2)? Their tools also run in the AI Bridge. The server class stays as it is, you only register it. Around each call the bridge then puts its authorization check, release, lock, limit and audit.

**Status:** tested on ABAP Platform 2023 with the demo server `ZCL_MCP2_DEMO_BASIC`: registering its tools, calls and errors. Writing tools were only tested outside SAP, against mcp2 1.0.0. Not tested yet: a call by an MCP client, and a server of a customer.

## What you need

- mcp2 and your server class stay installed, the bridge calls them. The service of mcp2 in SICF is no longer needed. Deactivate it once all clients use the bridge, otherwise the tools can still be called without the checks of the bridge.
- Your class has the interface `ZIF_MCP2_SERVER`, usually through `ZCL_MCP2_TOOL_SERVER_BASE` or `ZCL_MCP2_SERVER_BASE`. This is also true for [mcp2-702](https://github.com/abap-ai/mcp2-702), it has the same names. Servers for the first version, [mcp](https://github.com/abap-ai/mcp) with `ZIF_MCP_SERVER`, do not fit. mcp2 has a [guide for the change](https://github.com/abap-ai/mcp2/blob/main/docs/MigrationV1.md).
- mcp2, your class and the tool base should lie in the same software component. With all of them in `HOME` it works. A class in `$TMP` is not found, other combinations have not been tried.

mcp2 is archived, its author no longer maintains it. Write new tools [with the classes of the bridge](https://github.com/abap-ai-bridge/ai-bridge-mcp/blob/main/docs/tool-with-own-code.md).

## 1. Mark the reading tools

Look at `DEFINE_TOOLS` of your server. This is the only place where a change may be necessary. The bridge takes the kind of a tool from its annotations:

| Annotation in `DEFINE_TOOLS` | For the bridge |
| --- | --- |
| `read_only_hint = abap_true` | reads, activity 03. All database changes are rolled back after the call |
| `destructive_hint_set = abap_true`, `destructive_hint = abap_false` | creates data, activity 01 |
| nothing | may change or delete data, activity 23 |

So a reading tool without an annotation counts as writing. Add one line to it:

```abap
annotations = VALUE #( read_only_hint = abap_true )
```

## 2. Register the server

Create a class, paste this, change the three names and run it with F9:

```abap
CLASS zcl_my_mcp2_setup DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.
CLASS zcl_my_mcp2_setup IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    out->write( NEW zcl_aib_mcp2_setup( )->write( VALUE #(
      access_id    = 'SALES'
      toolset      = 'SALES_ORDERS'
      server_class = 'ZCL_MY_MCP_SERVER' ) ) ).
  ENDMETHOD.
ENDCLASS.
```

Each tool of the server becomes a row in `ZAIB_TOOL`, with `CLASS_NAME` = `ZCL_AIB_MCP2_TOOL` and `SOURCE` = your server class. The output says for each tool what it may do, and what the bridge does not take over. Access point and toolset are created if they are missing, existing ones are not changed.

- The tools are drafts. Check them and release them in the maintenance app, or set `release = abap_true`.
- If the server gets new tools, run the class again. Existing rows stay as they are, also their descriptions.
- If a name is used already, set `prefix = 'sd'`. `create_order` is then `sd__create_order`.
- Names in the bridge have only `a` to `z`, `0` to `9` and `_`, and at most 40 characters. `Create-Order` is `create_order`.

## 3. Authorizations

Users need `ZAIB_TOOL` for toolset and tool with activity 03, for writing tools also with the activity from step 1. Writing tools also need an access point with `MAY_WRITE = 'X'`.

**The bridge checks who may call a tool, not which data it returns.** mcp2 has no authorization check of its own, and the old code may have none either. Read the code before you release a tool.

If your server redefines `CHECK_AUTHORIZATION`, the bridge calls it before each call, with `AREA` and `SERVER` from table `ZMCP2_SERVERS`. If the class has several rows there, all of them must be allowed. Without a row both values are empty. So keep the row if your check uses them.

## Saving

The bridge saves after a writing tool has succeeded. If the tool reports an error, everything is rolled back.

**A `COMMIT WORK` in the old code, or in a BAPI or function it calls, breaks this.** The bridge cannot prevent or notice it:

- Data is saved although the tool reports an error afterwards.
- A tool with `read_only_hint` can still save data.

Search for `COMMIT`, `BAPI_TRANSACTION_COMMIT` and `ROLLBACK` in the code and remove them, if nobody else needs them. Otherwise the tool works too, but what it has committed stays.

## What is different

| In mcp2 | In the bridge |
| --- | --- |
| Structured result | the same |
| Text result | `{"text": "..."}`, several texts with a line break between them |
| Structured result that is a table | `{"result": [...]}`, without output schema |
| Links to resources, resources with a text | in `resources`, if there is no structured result |
| Image, audio, binary resource | not passed on, `leftOut` names the kind |
| Other contents beside a structured result | not passed on |
| Error with `isError` or `ZCX_MCP2_ERROR` | error with the same text, and rollback |
| Any other exception | "Internal error" with a reference, the text is in `ZAIB_AUDIT` |
| Instructions of the server | only copied if the access point is new |
| Title, icons, `idempotent_hint`, `open_world_hint` | not passed on |
| Resources, prompts, completions | do not exist |
| Questions back to the user, sampling | do not exist, `SUPPORTS_INPUT_REQUIRED` is false |
| Background tasks | do not exist. `CLIENT_SUPPORTS_TASKS` is false, a tool with `task_support = required` cannot be released |
| Name and version of the client, trace data, `_meta` | empty |
| Header check with `x_mcp_header` | does not take place |

Descriptions are cut off after 255 characters, longer ones are named in the output of step 2. Results may have up to 200,000 characters. `MAX_ROWS` has no effect, the old code does not know it.

## If something does not work

| Message | Reason |
| --- | --- |
| `The library mcp2 is not installed ...` | mcp2 is missing, not active or lies in another software component |
| `Class ... is missing, lies in another software component or is not a server of mcp2.` | wrong class name in `SOURCE`, class not active, or without `ZIF_MCP2_SERVER` |
| `... has 0 tools for the name ...` | the tool was renamed or removed in the server class |
| `... has 2 tools for the name ...` | two tools have the same name after the change to small letters and `_` |
| `No authorization for this tool.` | `CHECK_AUTHORIZATION` of the server class refused the call |

## Why dynamic calls

`ZCL_AIB_MCP2_TOOL` names no object of mcp2 statically, so the tool base can be activated without mcp2. It hands the call to `ZCL_MCP2_DISPATCH_LEGACY`, the dispatcher of mcp2 itself. So checks such as the one against the input schema work as before. No code of mcp2 is part of this repository. The tests load it from GitHub, it has the MIT License.
