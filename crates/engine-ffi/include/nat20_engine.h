/* The nat20-table engine as a library: one request line in, one response line out (brief §4).
 * The lines are the engine wire of nat20-table's contract, as nat20-api-server reads and writes
 * them over stdio. Paths come from NAT20_* environment variables, read once at first use.
 * One table per process; one thread at a time per engine. Kept by hand next to src/lib.rs. */
#ifndef NAT20_ENGINE_H
#define NAT20_ENGINE_H

#ifdef __cplusplus
extern "C" {
#endif

typedef struct N20Engine N20Engine;

/* A new engine session, or NULL if the engine failed to start. */
N20Engine *n20_engine_new(void);

/* One JSON response line (no newline) for one JSON request line, or NULL on NULL input,
 * non-UTF-8 input or an engine panic. Free it with n20_string_free. */
char *n20_engine_handle(N20Engine *engine, const char *line);

void n20_string_free(char *text);
void n20_engine_free(N20Engine *engine);

#ifdef __cplusplus
}
#endif

#endif
