// The five tools' names, descriptions and input schemas (design §5.1), as tools/list sends them.
let toolList = """
    [
      {"name": "table_status",
       "description": "Where the Mac's table launcher is: no table, opening (its step), open (title, id, waiting, playing or ended, \
    whether a phone sits, the hero an arrivals table saved), or failed (why, with the log's last lines); and the nat20-table \
    checkout's branch, commit and how far main has moved.",
       "inputSchema": {"type": "object", "properties": {}}},
      {"name": "table_choices",
       "description": "What can be opened: the adventures (id, title, the pack's own hero) and the heroes the arrivals book saved \
    (id, name, species, trade, level, the day written). fresh is false when no table server runs and the lists are the ones kept.",
       "inputSchema": {"type": "object", "properties": {}}},
      {"name": "open_table",
       "description": "Pulls main, builds the table, starts its server when it must and opens a table; answers with its link and the \
    code the iPhone scans, once it is open. A first build takes minutes. One table at a time: the menu's open table is stopped first.",
       "inputSchema": {"type": "object", "required": ["what"], "properties": {
         "what": {"type": "string", "description": "arrivals, or an adventure's id from table_choices"},
         "hero": {"type": "string", "description": "a saved hero's id, for an adventure; the pack's hero when absent"},
         "language": {"type": "string", "enum": ["en", "ru"], "description": "the table's language (adventure or book); en when absent"},
         "stop_game": {"type": "boolean", "description": "stop the menu's table even if its game is in play"},
         "stop_outside_server": {"type": "boolean", "description": "restart the server for a new build despite tables opened elsewhere"}
       }}},
      {"name": "table_code",
       "description": "The menu's open table's link and its code, again.",
       "inputSchema": {"type": "object", "properties": {}}},
      {"name": "stop_table",
       "description": "Stops the menu's open table. A game in play is stopped only with stop_game.",
       "inputSchema": {"type": "object", "properties": {
         "stop_game": {"type": "boolean", "description": "stop it even if its game is in play"}
       }}}
    ]
    """
