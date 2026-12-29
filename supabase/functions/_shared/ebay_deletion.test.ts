import { assertEquals } from "@std/assert";
import { challengeResponse } from "./ebay_deletion.ts";

Deno.test("the eBay challenge hashes code, token and endpoint in that order", async () => {
  // SHA-256 of "abc", from FIPS 180-2.
  assertEquals(await challengeResponse("a", "b", "c"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
});
