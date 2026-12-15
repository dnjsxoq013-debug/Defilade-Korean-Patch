extends Node

const URL = "https://raw.githubusercontent.com/dnjsxoq013-debug/Defilade-Korean-Patch/main/ko.json"
const CACHE = "user://ssm_ko_v1.json"
var revision = 0
var request: HTTPRequest
var words = {}
var parts = RegEx.new()

func _load_data(data, remote):
    if typeof(data) != TYPE_DICTIONARY or data.get("schema") != 1:
        return false
    var v = data.get("revision")
    if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or v <= revision or v > 999999999 or v != floor(v):
        return false
    var table = data.get("translations")
    if typeof(table) != TYPE_DICTIONARY or table.size() < 200 or table.size() > 20000:
        return false
    for k in table:
        if typeof(k) != TYPE_STRING or typeof(table[k]) != TYPE_STRING:
            return false
        if k.strip_edges().is_empty() or k.length() > 2000 or table[k].strip_edges().is_empty() or table[k].length() > 3000 or "[" in table[k] or "]" in table[k]:
            return false
    if remote:
        var f = FileAccess.open(CACHE + ".tmp", FileAccess.WRITE)
        if f == null:
            return false
        var encoded = JSON.stringify(data)
        f.store_string(encoded)
        f.close()
        if FileAccess.get_file_as_string(CACHE + ".tmp") != encoded:
            return false
        if DirAccess.rename_absolute(ProjectSettings.globalize_path(CACHE + ".tmp"), ProjectSettings.globalize_path(CACHE)) != OK:
            return false
    words = table
    revision = int(v)
    print("[SSM KO] revision ",revision," / ",words.size())
    return true

func _fetch():
    if not active:
        return
    request = HTTPRequest.new()
    request.timeout = 8
    request.body_size_limit = 2097152
    request.max_redirects = 0
    add_child(request)
    request.request_completed.connect(_received)
    if request.request(URL) != OK:
        request.queue_free()

func _received(result, status, _headers, body):
    request.queue_free()
    if active and result == HTTPRequest.RESULT_SUCCESS and status == 200:
        if _load_data(JSON.parse_string(body.get_string_from_utf8()), true):
            for state in tracked.values():
                var n = state.ref.get_ref()
                if is_instance_valid(n):
                    _restore(n,state)
                    state.erase("ignored")

func _translate(raw: String) -> String:
    var token = raw.strip_edges()
    if token.is_empty() or token.length() > 2000:
        return raw
    if words.has(token.to_upper()):
        return raw.replace(token, words[token.to_upper()])
    var lines = raw.split("\n")
    for i in lines.size():
        var m = parts.search(lines[i])
        if m == null:
            continue
        var key = " ".join(m.get_string(2).to_upper().split(" ",false))
        if words.has(key):
            lines[i] = m.get_string(1) + words[key] + m.get_string(3)
    return "\n".join(lines)



var tracked = {}
var korean = SystemFont.new()
var active = false
var tree_ref: SceneTree

func _mod_init(api):
    tree_ref = Engine.get_main_loop() as SceneTree
    korean.font_names = PackedStringArray(["Malgun Gothic", "Noto Sans CJK KR"])
    parts.compile(r"^(\s*(?:\[[^\]]{1,32}\]\s*|[•▶►»]\s*)*)(.+?)(\s*(?:\[/[^\]]+\]|\[[A-Za-z0-9+ ]+\]|\([A-Za-z0-9+ /%]+\)|[:：]\s*[\d.,/% :+-]*|\.{3}|…|\d+%?)*\s*)$")
    _load_data(JSON.parse_string(FileAccess.get_file_as_string(api.mod_dir.path_join("ko.json"))), false)
    if FileAccess.file_exists(CACHE):
        _load_data(JSON.parse_string(FileAccess.get_file_as_string(CACHE)), false)
    active = true
    call_deferred("_fetch")
    tree_ref.node_added.connect(_watch)
    tree_ref.node_removed.connect(_forget)
    tree_ref.process_frame.connect(_update_ui)
    _walk(tree_ref.root)
    api.log_info("Korean UI loaded: %d entries" % words.size())

func _walk(n):
    _watch(n)
    for child in n.get_children():
        _walk(child)

func _watch(n):
    if n is Label or n is Button or n is RichTextLabel:
        tracked[n.get_instance_id()] = {"ref": weakref(n)}

func _restore(n, state):
    if state.has("options") and n is OptionButton:
        for i in state.options:
            var pair = state.options[i]
            if i < n.item_count and n.get_item_text(i) == pair[1]:
                n.set_item_text(i,pair[0])
        state.erase("options")
    if not state.has("source"):
        return
    if n.text == state.output:
        n.text = state.source
    if state.has("settings") and n is Label:
        if n.label_settings == state.local_settings:
            n.label_settings = state.settings
        state.erase("settings")
    var key = state.key
    if n.get_theme_font(key) == korean:
        if state.previous != null:
            n.add_theme_font_override(key, state.previous)
        else:
            n.remove_theme_font_override(key)
    state.erase("source")

func _forget(n):
    var id = n.get_instance_id()
    if tracked.has(id):
        _restore(n, tracked[id])
        tracked.erase(id)

func _update_ui():
    if not active:
        return
    for id in tracked.keys():
        var state = tracked.get(id)
        if state == null:
            continue
        var n = state.ref.get_ref()
        if not is_instance_valid(n):
            tracked.erase(id)
            continue
        if not n.is_visible_in_tree():
            continue
        if n is OptionButton:
            if not state.has("options"):
                state.options = {}
            for i in n.item_count:
                var original = n.get_item_text(i)
                if state.options.has(i) and original == state.options[i][1]:
                    continue
                var localized = _translate(original)
                if localized != original:
                    state.options[i] = [original, localized]
                    n.set_item_text(i, localized)
            continue
        var raw: String = n.text
        if raw == state.get("output", "") and state.has("source"):
            continue
        if raw == state.get("ignored", "") and not state.has("source"):
            continue
        _restore(n, state)
        var localized_text = _translate(raw)
        if localized_text == raw:
            state.ignored = raw
            continue
        state.erase("ignored")
        var font_key = "normal_font" if n is RichTextLabel else "font"
        state.source = raw
        state.output = localized_text
        state.key = font_key
        state.previous = n.get_theme_font(font_key) if n.has_theme_font_override(font_key) else null
        if n is Label and n.label_settings != null:
            state.settings = n.label_settings
            state.local_settings = n.label_settings.duplicate()
            state.local_settings.font = korean
            n.label_settings = state.local_settings
        n.add_theme_font_override(font_key, korean)
        n.text = state.output

func _mod_unload():
    active = false
    if is_instance_valid(request):
        request.cancel_request()
        request.queue_free()
    if tree_ref != null:
        if tree_ref.process_frame.is_connected(_update_ui):
            tree_ref.process_frame.disconnect(_update_ui)
        if tree_ref.node_added.is_connected(_watch):
            tree_ref.node_added.disconnect(_watch)
        if tree_ref.node_removed.is_connected(_forget):
            tree_ref.node_removed.disconnect(_forget)
    for state in tracked.values():
        var n = state.ref.get_ref()
        if is_instance_valid(n):
            _restore(n, state)
    tracked.clear()

