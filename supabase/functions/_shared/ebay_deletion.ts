/** eBay checks that we own the endpoint: SHA-256 of its code, our token and our URL, in that order. */
export async function challengeResponse(code: string, token: string, endpoint: string): Promise<string> {
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(code + token + endpoint));
  return [...new Uint8Array(hash)].map((b) => b.toString(16).padStart(2, "0")).join("");
}
