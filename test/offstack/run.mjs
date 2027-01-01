// Runs the ABAP Unit tests on Node.js. Needs no SAP system.
// Not covered here: DCL, client handling, real authorizations. Those tests only run in the system.
import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const build = join(root, "build");
// Version 1.0.0. MIT License, only loaded for the tests
const MCP2 = "cc9bb1849ee7f6d37868900532581e27502bf9fd";
const OPEN_ABAP_CORE = "84cd297ed4403619e848e9b2552beed47215ae72";

rmSync(build, { recursive: true, force: true });
mkdirSync(build);
cpSync(join(root, "src"), join(build, "src"), {
  recursive: true,
  // CDS, DCL, RAP and authorization objects cannot be transpiled
  filter: (path) => !/\.(suso|auth)\.xml$/.test(path),
});
// The glue for mcp2 runs against the real library here. In SAP it has unit tests with doubles.
cpSync(join(root, "test/mcp2"), join(build, "src/zaib_test_mcp2"), { recursive: true });
cpSync(join(root, "test/offstack/setup.mjs"), join(build, "setup.mjs"));
writeFileSync(join(build, "abap_transpile.json"), JSON.stringify({
  input_folder: "src",
  output_folder: "output",
  libs: [
    { url: "https://github.com/open-abap/open-abap-core", ref: OPEN_ABAP_CORE },
    { url: "https://github.com/abap-ai/mcp2", ref: MCP2 },
  ],
  write_unit_tests: true,
  options: {
    addFilenames: true,
    addCommonJS: true,
    unknownTypes: "runtimeError",
    // Here a cast to a type that is only known at runtime always works
    skip: [{ object: "ZCL_AIB_MCP2_TOOL", class: "ltcl_test", method: "not_a_server" }],
    setup: { filename: "../setup.mjs", preFunction: "setup" },
  },
}, null, 2));

const run = (args) => {
  const { status, error } = spawnSync(process.execPath, args, { cwd: build, stdio: "inherit" });
  if (error) throw error;
  if (status !== 0) process.exit(status ?? 1);
};
run([join(root, "node_modules/@abaplint/transpiler-cli/abap_transpile")]);
run(["output/index.mjs"]);
