#!/usr/bin/env python3
"""A fake OpenAI and eBay for local HTTP tests. It never runs in production.

The test picks a reply by sending the phone text "standin:<name>" with a scan.
GET /calls returns how many scans and pictures were asked for.
"""
import base64, http.server, json, re, struct, sys, threading, time

TRAITS = {
    "brand": "", "model_family": "", "variant": "", "dial_color": "unknown", "bezel_type": "unknown",
    "complications": [], "case_shape": "unknown", "case_material": "unknown", "strap_type": "unknown",
    "visible_dial_text": [], "optional_candidate_refs": [],
}
STEEL_DIVER = {
    "dial_color": "black", "bezel_type": "dive", "case_shape": "round", "case_material": "steel",
    "strap_type": "metal_bracelet",
}
REPLIES = {
    "sure": {"brand": "Rolex", "model_family": "Submariner", **STEEL_DIVER},
    "choose": {"brand": "Rolex", "model_family": "Submariner", "optional_candidate_refs": ["126500LN"], **STEEL_DIVER},
    "unlisted": {"brand": "Kurono", "model_family": "Toki", "dial_color": "white"},
    "unknown": {},
    # The pictures of these two never succeed. See image_reply.
    "bad-picture": {"brand": "Cartier", "model_family": "Crash", "dial_color": "cream"},
    "no-credits": {"brand": "Tissot", "model_family": "PRX", "dial_color": "blue"},
}
REPLIES["fallback"] = REPLIES["sure"]

calls = {"scans": 0, "images": 0, "searches": 0}
lock = threading.Lock()


def webp(is_cutout):
    """Only the outer chunks. Nothing in the tests reads the pixels."""
    tags = [b"VP8X", b"ALPH", b"VP8 "] if is_cutout else [b"VP8 "]
    body = b"WEBP" + b"".join(tag + struct.pack("<I", 4) + b"\1\2\3\4" for tag in tags)
    return b"RIFF" + struct.pack("<I", len(body)) + body


def scan_reply(body):
    found = re.search(rb"standin:([a-z-]+)", body)
    name = found.group(1).decode() if found else "unknown"
    if name == "down":
        return 503, {"error": {"message": "stand-in is down"}}
    text = json.dumps({**TRAITS, **REPLIES[name]})
    if name == "fallback" and json.loads(body)["model"] == "gpt-6-luna":
        text = "not json"
    return 200, {
        "choices": [{"message": {"content": text}}],
        "usage": {"prompt_tokens": 1300, "completion_tokens": 150},
    }


def image_reply(body):
    if b"Tissot PRX" in body:
        return 429, {"error": {"code": "insufficient_quota"}}
    time.sleep(1)  # Long enough for a second person to ask for the same look.
    picture = webp(b"Cartier Crash" not in body)
    return 200, {
        "data": [{"b64_json": base64.b64encode(picture).decode()}],
        "usage": {"input_tokens": 500, "output_tokens": 1000,
                  "input_tokens_details": {"image_tokens": 300, "text_tokens": 200}},
    }


def search_reply(body):
    time.sleep(1)  # Long enough for a second person to ask for the same price.
    shops = [(1, 900), (2, 1000), (3, 1200)] if b"Kurono Toki" in body else [(1, 900)]
    listings = [{"url": f"https://shop{n}.example/w", "title": "Kurono Toki", "price": price,
                 "currency": "USD", "condition": "used"} for n, price in shops]
    return 200, {
        "output": [
            {"type": "web_search_call", "action": {"type": "search", "sources": [{"url": l["url"]} for l in listings]}},
            {"type": "message", "content": [{"text": json.dumps({"listings": listings})}]},
        ],
        "usage": {"input_tokens": 10000, "output_tokens": 1000},
    }


def ebay_items(path):
    """eBay sells the PRX, one version of it for more. It has nothing else, so other prices use the web search."""
    if "T137.407" in path:
        title, prices = "Tissot PRX T137.407.11.041.00", (600, 620, 640)
    elif "PRX" in path:
        title, prices = "Tissot PRX", (200, 300, 400, 650)
    else:
        return []
    return [{"title": title, "itemWebUrl": f"https://www.ebay.com/itm/{n}", "conditionId": "3000",
             "seller": {"username": f"seller{n}"}, "price": {"value": str(price), "currency": "USD"}}
            for n, price in enumerate(prices)]


LOOKALIKES = [{"title": "Tissot PRX T137.407.11.041.00", "seller": {"username": f"seller{n}"}} for n in range(3)]


class Handler(http.server.BaseHTTPRequestHandler):
    def reply(self, status, payload):
        data = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        self.reply(200, {"itemSummaries": ebay_items(self.path)} if self.path.startswith("/buy/browse/") else calls)

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("content-length", 0)))
        kind = {"/v1/chat/completions": "scans", "/v1/images/edits": "images", "/v1/responses": "searches"}.get(self.path)
        if self.path == "/identity/v1/oauth2/token":
            self.reply(200, {"access_token": "standin", "expires_in": 7200})
        elif self.path.startswith("/buy/browse/v1/item_summary/search_by_image"):
            self.reply(200, {"itemSummaries": LOOKALIKES})
        elif kind:
            with lock:
                calls[kind] += 1
            self.reply(*{"scans": scan_reply, "images": image_reply, "searches": search_reply}[kind](body))
        else:
            self.reply(404, {"error": {"message": "no such path"}})

    def log_message(self, *_):
        pass


if __name__ == "__main__":
    # The Edge Function calls from inside Docker, so loopback alone is not enough on Linux.
    http.server.ThreadingHTTPServer(("0.0.0.0", int(sys.argv[1])), Handler).serve_forever()
