/* Links the staticlib into a plain C program and asks for `hello` (macOS CI, brief §7 step 1). */
#include <stdio.h>
#include <string.h>
#include "nat20_engine.h"

int main(void) {
    N20Engine *engine = n20_engine_new();
    if (!engine) { fputs("engine did not start\n", stderr); return 1; }
    char *answer = n20_engine_handle(engine, "{\"v\":1,\"id\":\"h-1\",\"viewer\":\"dm\",\"cmd\":\"hello\"}");
    if (!answer) { fputs("no answer\n", stderr); return 1; }
    puts(answer);
    int ok = strstr(answer, "\"ok\":true") != NULL && strstr(answer, "schema_sha256") != NULL;
    n20_string_free(answer);
    n20_engine_free(engine);
    return ok ? 0 : 1;
}
