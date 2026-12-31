const fixture = new URL("./fixtures/catalog-sample.json", import.meta.url);
const script = new URL("./import-catalog.ts", import.meta.url);

function eq(actual: unknown, expected: unknown) {
  if (actual !== expected) throw new Error(`expected ${expected}, got ${actual}`);
}

Deno.test("dry-run importer counts unique brand+reference rows and writes nothing", async () => {
  const cmd = new Deno.Command("deno", {
    args: ["run", "--allow-read", "--allow-env", script.pathname, "--file", fixture.pathname, "--dry-run"],
    stdout: "piped",
    stderr: "piped",
  });
  const out = await cmd.output();
  const text = new TextDecoder().decode(out.stdout);
  eq(out.code, 0);
  eq(text.includes("2 unique brand+reference rows from 3 input rows"), true);
  eq(text.includes("dry-run"), true);
});

Deno.test("importer refuses a hosted write", async () => {
  const cmd = new Deno.Command("deno", {
    args: ["run", "--allow-read", "--allow-env", script.pathname, "--file", fixture.pathname, "--write"],
    env: { SUPABASE_URL: "https://example.supabase.co" },
    stdout: "piped",
    stderr: "piped",
  });
  const out = await cmd.output();
  eq(out.code === 0, false);
  const err = new TextDecoder().decode(out.stderr) + new TextDecoder().decode(out.stdout);
  eq(err.includes("local http URL"), true);
});
