// Fake Responses server for tests with no model (brief §5.3). Copied from the 2026-11-28 agent-loop
// comparison (project file engine/siwc/sdk-compare/fake.mjs). Refuses what Sign in with ChatGPT refuses.
// A fake POST /v1/responses that streams like SIWC: turn 1 calls roll_check, turn 2 (after a tool
// result) calls narrate, a 3rd call (if any) answers text. Records every request body and header.
import { createServer } from "node:http";
export function startFake() {
  const log = [];
  const server = createServer(async (req, res) => {
    let body = ""; for await (const c of req) body += c;
    const json = body ? JSON.parse(body) : {};
    log.push({ path: req.url, auth: req.headers.authorization, headers: Object.keys(req.headers), body: json });
    if (!req.url.endsWith("/responses")) { res.writeHead(404).end(); return; }
    // SIWC rules: store must be false, stream true, no previous_response_id.
    const refuse = [];
    if (json.store !== false) refuse.push(`store=${json.store}`);
    if (json.stream !== true) refuse.push(`stream=${json.stream}`);
    if (json.previous_response_id) refuse.push("previous_response_id");
    for (const k of ["max_output_tokens", "temperature", "top_p", "prompt_cache_retention"]) if (k in json) refuse.push(k);
    const refs = JSON.stringify(json.input ?? "").match(/item_reference/g);
    if (refs) refuse.push("item_reference in input (needs store)");
    if (refuse.length) { res.writeHead(400, { "content-type": "application/json" }).end(JSON.stringify({ error: { message: "SIWC refuses: " + refuse.join(", "), type: "invalid_request_error" } })); return; }
    const outputs = (json.input ?? []).filter((i) => i.type === "function_call_output").length;
    const n = log.filter((l) => l.path.endsWith("/responses")).length;
    res.writeHead(200, { "content-type": "text/event-stream" });
    let seq = 0;
    const send = (type, data) => res.write(`event: ${type}\ndata: ${JSON.stringify({ type, sequence_number: seq++, ...data })}\n\n`);
    const id = `resp_${n}`;
    const base = { id, object: "response", created_at: 1, model: json.model, status: "in_progress", output: [], tools: json.tools ?? [], parallel_tool_calls: true, tool_choice: "auto", text: { format: { type: "text" } } };
    send("response.created", { response: base });
    let item;
    if (outputs < 2) {
      const name = outputs === 0 ? "roll_check" : "narrate";
      const args = outputs === 0 ? JSON.stringify({ who: "bren", skill: "athletics", why: "wall" }) : JSON.stringify({ text: "Брен переваливается через ограду." });
      item = { type: "function_call", id: `fc_${n}`, call_id: `call_${n}`, name, arguments: args, status: "completed" };
      send("response.output_item.added", { output_index: 0, item: { ...item, arguments: "", status: "in_progress" } });
      send("response.function_call_arguments.delta", { output_index: 0, item_id: item.id, delta: args });
      send("response.function_call_arguments.done", { output_index: 0, item_id: item.id, arguments: args });
      send("response.output_item.done", { output_index: 0, item });
    } else {
      const text = "Готово.";
      item = { type: "message", id: `msg_${n}`, role: "assistant", status: "completed", content: [{ type: "output_text", text, annotations: [] }] };
      send("response.output_item.added", { output_index: 0, item: { ...item, content: [], status: "in_progress" } });
      send("response.content_part.added", { output_index: 0, item_id: item.id, content_index: 0, part: { type: "output_text", text: "", annotations: [] } });
      send("response.output_text.delta", { output_index: 0, item_id: item.id, content_index: 0, delta: text });
      send("response.output_text.done", { output_index: 0, item_id: item.id, content_index: 0, text });
      send("response.content_part.done", { output_index: 0, item_id: item.id, content_index: 0, part: item.content[0] });
      send("response.output_item.done", { output_index: 0, item });
    }
    send("response.completed", { response: { ...base, status: "completed", output: [item], usage: { input_tokens: 1000, input_tokens_details: { cached_tokens: 800 }, output_tokens: 20, output_tokens_details: { reasoning_tokens: 0 }, total_tokens: 1020 } } });
    res.end();
  });
  return new Promise((r) => server.listen(0, "127.0.0.1", () => r({ url: `http://127.0.0.1:${server.address().port}/v1`, log, close: () => server.close() })));
}
