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
            for id in hints.keys(): _hint_refresh(id)
            for state in tracked.values():
                var n = state.ref.get_ref()
                if is_instance_valid(n):
                    _restore(n,state)
                    state.erase("ignored")

var metric = RegEx.new()
var amount_first = RegEx.new()
var counted = ["BASES SUPPLIED","BASES CUT OFF","BASES LOST","BASES CAPTURED","SOLDIERS REMAINING","MEN REMAINING","PLAYERS READY","PLAYERS CONNECTED","UNITS SELECTED","SQUADS SELECTED","UNITS REMAINING","SECONDS REMAINING","MINUTES REMAINING","DAYS REMAINING"]

func _dynamic(text:String) -> String:
    var key = text.to_upper()
    var num = amount_first.search(key)
    if num != null:
        var suffix = num.get_string(2)
        var value = num.get_string(1)
        if suffix == "/MIN":
            return "분당 " + value
        var singular={"BASE":"BASES","MAN":"MEN","SOLDIER":"SOLDIERS","UNIT":"UNITS","SQUAD":"SQUADS","PLAYER":"PLAYERS","SECOND":"SECONDS","MINUTE":"MINUTES","DAY":"DAYS"}
        var first=suffix.get_slice(" ",0)
        if singular.has(first): suffix=singular[first]+suffix.substr(first.length())
        if suffix in counted and words.has(suffix):
            return value + words[suffix]
    if key.begins_with("SECTION ") and key.substr(8).is_valid_int():
        return words.get("SECTION NUMBER","제{n}분대").replace("{n}",key.substr(8))
    if num!=null and num.get_string(2) in ["MAN","MEN"]:
        return num.get_string(1)+"명"
    var m = metric.search(key)
    if m != null:
        var label = m.get_string(1).strip_edges()
        var number = m.get_string(3)
        if label == "DAY": return number+"일차"
        if label == "TEAM": return number+"팀"
        if words.has(label):
            var unit = {"S":"초","SEC":"초","SECS":"초","MIN":"분","MINS":"분","M":"m","KM":"km","%":"%","":""}.get(m.get_string(4),"")
            return words[label]+m.get_string(2)+number+unit
    for sep in [" · "," | ","  •  "," — ",": "]:
        if sep in text:
            var fields = text.split(sep)
            for j in fields.size():
                var part = fields[j].strip_edges().to_upper()
                if words.has(part) and not "{" in words[part]:
                    fields[j] = words[part]
                elif part != "" and fields[j].length()<text.length() and not ":" in part:
                    fields[j] = _dynamic(fields[j])
            return sep.join(fields)
    return text

func _translate(raw: String) -> String:
    var token = raw.strip_edges()
    if token.is_empty() or token.length() > 2000:
        return raw
    if words.has(token.to_upper()):
        return raw.replace(token, words[token.to_upper()])
    if "·" in token:
        var place = _place_tag(token)
        if place != token:
            return raw.replace(token,place)
    var lines = raw.split("\n")
    for i in lines.size():
        var plain = lines[i].strip_edges()
        if plain.is_empty(): continue
        var translated = words.get(plain.to_upper(), "")
        if translated == "": translated = _dynamic(plain)
        if translated != plain:
            lines[i] = lines[i].replace(plain,translated)
            continue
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
    metric.compile(r"^([A-Z][A-Z .'-]*?)(\s*:\s*|\s+)([+-]?\d[\d.,:/]*)(?:\s*(S|SEC|SECS|MIN|MINS|M|KM|%))?$")
    amount_first.compile(r"^([+-]?\d[\d,.]*)\s*([A-Z /]+)$")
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

var hints = {}

func _hint_refresh(id):
    var h = hints.get(id)
    if h == null: return
    var n = h.ref.get_ref()
    if not is_instance_valid(n): return
    for prop in h.props:
        var original = n.get(prop)
        if h.has(prop) and original == h[prop][1]:
            if h[prop][2] == revision: continue
            original = h[prop][0]
        var output = _translate(original)
        h[prop] = [original,output,revision]
        if n.get(prop) != output: n.set(prop,output)

func _hint_clear(id):
    var h = hints.get(id)
    if h == null: return
    var n = h.ref.get_ref()
    if is_instance_valid(n):
        if n.mouse_entered.is_connected(h.cb): n.mouse_entered.disconnect(h.cb)
        for prop in h.props:
            if h.has(prop) and n.get(prop) == h[prop][1]: n.set(prop,h[prop][0])
    hints.erase(id)

func _watch(n):
    _hud_watch(n)
    if n is Control and (not n.tooltip_text.is_empty() or n is BaseButton or n is LineEdit or n is TextEdit):
        var id = n.get_instance_id()
        if not hints.has(id):
            var cb = _hint_refresh.bind(id)
            var props = ["tooltip_text"]
            if n is LineEdit or n is TextEdit: props.append("placeholder_text")
            hints[id] = {"ref":weakref(n),"cb":cb,"props":props}
            n.mouse_entered.connect(cb)
            _hint_refresh(id)
    if n is Label or n is Button or n is RichTextLabel or n is Label3D:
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
    if n is Label3D:
        if n.font == korean:
            n.font = state.previous
        state.erase("source")
        return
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
    _hint_clear(n.get_instance_id())
    _hud_clear(n)
    var id = n.get_instance_id()
    if tracked.has(id):
        _restore(n, tracked[id])
        tracked.erase(id)

func _update_ui():
    if not active:
        return
    _hud_refresh()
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
        if n is Label3D:
            state.previous = n.font
            n.font = korean
            n.text = localized_text
            continue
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
    for id in hints.keys(): _hint_clear(id)
    for row in hud.values():
        var target = row[0].get_ref()
        if is_instance_valid(target):
            _hud_clear(target)
    hud.clear()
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

var hud = {}
var hud_tick = 0
func _hud_watch(n):
    if not n is Control or hud.has(n.get_instance_id()):
        return
    var kind = ""
    var sc = n.get_script()
    if sc != null and sc.resource_path=="res://scripts/ui/front_gen_view.gd":
        kind = "generator"
    elif "page" in n and n.page is CanvasLayer and n.page.get_script()!=null and n.page.get_script().resource_path=="res://scripts/ui/campaign_page.gd":
        kind = "warcard" if "id" in n else "campaign"
    elif n is Button and "word" in n and n.word in ["START","BACK"] and ("chevron" in n or "primary" in n):
        kind = "campaign_button"
    elif sc != null and sc.resource_path=="res://scripts/ui/command_strip.gd" and "_parts" in n:
        kind = "orders"
    elif sc != null and sc.resource_path=="res://scripts/ui/squad_deck.gd" and "_rparts" in n:
        kind = "deck"
    elif "_photo" in n and "_watch" in n and "vm" in n and sc!=null and sc.resource_path=="":
        kind = "soldier"
    elif sc != null and sc.resource_path=="res://scripts/ui/foot_bar.gd" and "_throws" in n:
        kind = "foot"
    elif "rank_w" in n and "head" in n and "rows" in n and "said" in n and "count" in n:
        kind = "section"
    elif sc != null and sc.resource_path=="" and "hot" in n and str(sc.get_script_constant_map().get("WORD","")).strip_edges().to_upper()=="CREATE SQUAD":
        kind = "form"
    elif n.name == "WorldTags" and "_items" in n:
        kind = "map"
    elif n.name == "Stock" and "hits" in n and "supply" in n:
        kind = "stock"
    elif n.name == "FrontReserveChip" and "vm" in n:
        kind = "reserve"
    elif n.name == "FrontLineBar" and "vm" in n:
        kind = "morale"
    elif n.name == "Pause" and "paused" in n:
        kind = "pause"
    elif "lines" in n and n.get_script()!=null and n.get_script().resource_path=="" and not "guide" in n and n.lines is Array:
        kind = "notices"
    elif n.name == "Radio" and "net" in n:
        kind = "radio"
    elif n.tooltip_text.begins_with("Ping a spot"):
        kind = "ping"
    elif "tool" in n and "label" in n and "has_queue" in n:
        kind = "tool"
    elif "drawer" in n and "d" in n and "section" in n:
        kind = "card"
    elif "_heads" in n and "only_foot" in n:
        kind = "drawer"
    elif "count" in n and "open" in n and "hover" in n and n is not Button and n.get_parent() is VBoxContainer:
        kind = "men"
    if kind == "":
        return
    var ink = Node2D.new()
    ink.name = "SSM_KO_Caption"
    var cb = _hud_draw.bind(n,kind,ink)
    hud[n.get_instance_id()] = [weakref(n),cb,kind,"",ink,n.tooltip_text]
    ink.draw.connect(cb)
    n.add_child.call_deferred(ink,false,Node.INTERNAL_MODE_BACK)
    n.draw.connect(ink.queue_redraw)

func _hud_clear(n):
    var id = n.get_instance_id()
    if not hud.has(id):
        return
    var slot = hud[id]
    var ink = slot[4]
    if is_instance_valid(ink):
        if n.draw.is_connected(ink.queue_redraw):
            n.draw.disconnect(ink.queue_redraw)
        ink.hide()
        ink.queue_free()
    n.queue_redraw()
    hud.erase(id)

func _caption(n,box,key,fs=10):
    if not words.has(key):
        return
    var label = words[key]
    var sz = fs
    while sz > 8 and korean.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x > box.size.x-2:
        sz -= 1
    n.draw_rect(box,Color("242429"))
    var baseline = box.position + Vector2(0,round((box.size.y + korean.get_ascent(sz) - korean.get_descent(sz))/2.0))
    n.draw_string(korean,baseline,label,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,sz,Color("f0efeb"))

func _hud_draw(n,kind,ink):
    if not active or not is_instance_valid(n):
        return
    var w = n.size.x
    var h = n.size.y
    match kind:
        "generator":
            _generator(n,ink)
        "campaign":
            _campaign(n.page,ink)
        "campaign_button":
            _gt(ink,Rect2(19,5,w-25,h-10) if n.word=="BACK" else Rect2(w/2-37,h/2-10,61,20),n.word,13)
        "warcard":
            if n.id in ["war:carry","war:new"]:
                var lines=n.page.card_words(n.id)
                if lines.size()>0:_gt(ink,Rect2(6,h-24,92,19),lines[0],12)
                if lines.size()>1 and str(lines[1]).begins_with("DAY "):
                    _gt(ink,Rect2(7,24,48,14),str(lines[1]).substr(4)+"일차",10)
        "orders":
            _command_labels(ink,n._parts)
        "deck":
            _command_labels(ink,n._rparts)
            if w==362 and n.vm is Dictionary and n._rparts.size()>0:
                if n._rparts[-1][0] in [19,20,21] and n._rparts[-1][1].end.x<185:
                    _caption(ink,Rect2(190,n._rparts[-1][1].position.y+3,157,18),"DISBAND",11)
                var ammo = n.vm.get("ammo",{})
                if ammo is Dictionary and ammo.has("word"):
                    _caption(ink,Rect2(5,n._ammo_y+4,39,15),"AMMO")
                    _caption(ink,Rect2(187,n._ammo_y+4,110,15),str(ammo.word).to_upper())
                if n._ord.size()==3 and n.vm.get("orders") is Dictionary:
                    var toggles = [n.vm.orders.get("auto"),n.vm.orders.get("save"),n.vm.get("vision")]
                    for j in 3:
                        var box = n._ord[j]
                        if not box is Rect2 or toggles[j]==null:continue
                        var k = ["AUTO RE-ARM","PRESERVE AMMO","VISION"][j]
                        ink.draw_rect(box,Color("242429"))
                        ink.draw_string(korean,box.position+Vector2(1,11),words.get(k,k)+" "+words.get("STATE ON" if toggles[j] else "STATE OFF",""),HORIZONTAL_ALIGNMENT_LEFT,box.size.x,10,Color.WHITE)
                for team in n._teams:
                    if team is Array and team.size()>1 and team[0] in [0,1] and team[1] is Rect2:
                        _caption(ink,team[1],"ALPHA" if team[0]==0 else "BRAVO")
        "soldier":
            if w==300 and h==205 and n.vm is Dictionary and n.vm.has("ladder") and n.vm.has("temper"):
                var vm = n.vm
                if vm.get("kicker",[]).size()==1:
                    _caption(ink,Rect2(48,10,116,15),str(vm.kicker[0]).to_upper())
                if vm.ladder.size()==5:
                    for j in 5:
                        _caption(ink,Rect2(7+62*j,85,34,15),str(vm.ladder[j]))
                var rank = str(vm.get("rank","")).to_upper()
                if rank in ["PRIVATE","PRIVATE FIRST CLASS","CORPORAL","SERGEANT","STAFF SERGEANT"]:
                    var size_x = {"PRIVATE":55,"PRIVATE FIRST CLASS":142,"CORPORAL":74,"SERGEANT":72,"STAFF SERGEANT":110}[rank]
                    _caption(ink,Rect2(49,47,size_x,17),"PVT" if rank=="PRIVATE" else rank)
                if vm.get("stats",[]).size()>0 and vm.stats[0].size()>=2 and vm.stats[0][1]=="DOWN":
                    _caption(ink,Rect2(12,128,46,15),"HUD DOWN")
                _caption(ink,Rect2(226,113,61,15),str(vm.temper).to_upper())
                _caption(ink,Rect2(235,128,51,15),"TEMPER")
                _caption(ink,Rect2(24,148,79,17),str(vm.get("word","")).to_upper())
                _caption(ink,Rect2(122,148,44,17),"VISION")
                _caption(ink,Rect2(184,148,38,17),"STATS")
                _caption(ink,Rect2(242,148,45,17),"WATCH")
                _caption(ink,Rect2(20,174,93,18),"AUTO RE-ARM")
                _caption(ink,Rect2(159,174,98,18),"PRESERVE AMMO")
        "foot":
            _command_labels(ink,n._throws)
            if "_plays" in n and n._plays.size()==12 and n._plays[1] is Rect2:
                _caption(ink,n._plays[1].grow(-4),"AUTO",9)
        "form":
            if w>=100 and h>=22:
                _caption(ink,Rect2(21,4,w-24,h-8),"CREATE SQUAD",11)
        "section":
            _section_labels(n,ink)
        "map":
            for item in n._items:
                if not item is Dictionary or not item.get("p") is Vector2:
                    continue
                var lines = item.get("lines",[])
                if lines.size()!=1 or lines[0].size()!=1 or lines[0][0].size()<1:
                    continue
                var raw = str(lines[0][0][0])
                var label = _place_tag(raw)
                if label == raw:
                    continue
                var pt = item.p.round()
                var width = maxf(90,48+9*raw.get_slice("·",1).strip_edges().length())
                var rect = Rect2(pt-Vector2(width/2,10),Vector2(width,20))
                ink.draw_rect(rect,Color("242429"))
                if item.get("bar") is Color and item.bar.a>0:
                    ink.draw_rect(Rect2(rect.position,Vector2(3,20)),item.bar)
                ink.draw_string(korean,rect.position+Vector2(0,14),label,HORIZONTAL_ALIGNMENT_CENTER,width,12,Color.WHITE)
        "stock":
            if typeof(n.hits) == TYPE_DICTIONARY:
                for key in ["supply","men","army"]:
                    var r = n.hits.get(StringName(key))
                    if typeof(r) == TYPE_RECT2:
                        _caption(ink,Rect2(r.position.x+4,r.end.y-15,min(52,r.size.x-5),14),key.to_upper())
        "tool":
            var key = str(n.label).replace("\n"," ").strip_edges().to_upper()
            if w > 40 and h > 35:
                var tall = key.length() > 12 or h < 60
                var band = 27 if tall else 18
                _caption(ink,Rect2(1,h-band,w-2,band-1),key,11)
                if key == "TRENCH" and n.cost == 0:
                    _caption(ink,Rect2(4,4,36,17),"FREE")
        "card":
            if typeof(n.d) == TYPE_DICTIONARY and w >= 50 and h >= 36:
                var key = str(n.d.get("name","")).to_upper()
                _caption(ink,Rect2(2,h-18,w-4,17),key,11)
        "drawer":
            if "console" in n and n.console:
                _caption(ink,Rect2(12,9,38,17),"ARMY")
            for head in n._heads:
                if head is Array and head.size() >= 2:
                    _caption(ink,Rect2(12,head[1]-10,66,14),str(head[0]).to_upper())
        "reserve":
            if n.vm is Dictionary and n.vm.get("units",-1) == 0:
                _caption(ink,Rect2(8,6,58,18),"RESERVE")
                _caption(ink,Rect2(w-58,6,50,18),"EMPTY")
        "pause":
            if w >= 90:
                _caption(ink,Rect2(4,4,47,16),"RESUME" if n.paused else "PAUSE")
        "ping":
            _caption(ink,Rect2(21,4,39,16),"PING")
        "notices":
            if w==300 and h>=25:
                for i in n.lines.size():
                    var row = n.lines[n.lines.size()-1-i]
                    if not row is Array or row.size()<3: continue
                    var msg = _notice(str(row[1]),int(row[2]))
                    if msg!="":
                        var y = h-15-25*i
                        var col = Color("f08075") if msg.begins_with("전사") else Color("ece6d3")
                        ink.draw_rect(Rect2(2,y-10,282,20),Color("242429"))
                        ink.draw_string(korean,Vector2(12,y+4),msg,HORIZONTAL_ALIGNMENT_LEFT,268,11,col)
        "radio":
            if str(n.net).to_upper()=="SQUADS" and w>=120:
                _caption(ink,Rect2(22,4,51,18),"RADIO SQUADS")
            if "said" in n and "_said_at" in n and "_life" in n and "who" in n and Time.get_ticks_msec()*0.001-n._said_at < n._life:
                var line = _speech(str(n.said))
                if line!="":
                    var sender = _person(str(n.who))
                    for unit in ["RIFLE SQUAD","RECON SQUAD","SUPPORT SQUAD"]:
                        if sender.begins_with(unit+" "):
                            sender = sender.replace(unit,words.get(unit,unit))
                    var full = sender+"   "+line
                    var span = minf(725,maxf(215,24+8*(str(n.who).length()+str(n.said).length())))
                    ink.draw_rect(Rect2(w+10,3,span,20),Color("242429"))
                    ink.draw_string(korean,Vector2(w+20,17),full,HORIZONTAL_ALIGNMENT_LEFT,span-12,11,Color.WHITE)
            if str(n.net).to_upper() == "COMMAND" and w >= 120:
                _caption(ink,Rect2(22,4,61,18),"COMMAND")
        "men":
            if w >= 80 and h == 26:
                _caption(ink,Rect2(31,4,31,18),"MEN")
        "morale":
            if n.vm is Dictionary and n._why == "" and float(n.vm.get("grace",0)) > 0 and w >= 800:
                _caption(ink,Rect2(w/2-46,82,132,16),"BEFORE MORALE COUNTS")

var place_cache = {}
const VOWELS = {"a":0,"e":5,"i":20,"y":20,"o":8,"u":13,"ya":2,"yu":17,"ye":7,"yo":12}
const INITIAL = {"b":7,"c":14,"ch":14,"d":3,"f":17,"g":0,"h":18,"kh":18,"k":15,"l":5,"m":6,"n":2,"p":17,"r":5,"s":9,"sh":9,"t":16,"v":7,"z":12,"zh":12,"ts":14,"j":12}
const FINAL = {"n":4,"m":16,"l":8}

func _place_tag(raw:String) -> String:
    if raw.length()<4 or raw.length()>120 or raw[1]!=" " or not raw[0] in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
        return raw
    var fields = raw.split("·")
    if fields.size()<2 or fields[0].strip_edges().length()!=1:
        return raw
    var town = fields[1].strip_edges().to_upper()
    if town.length()<3 or town.length()>28:
        return raw
    var ko = words.get("GEN "+town,words.get(town,place_cache.get(town,"")))
    if ko == "":
        for ch in town:
            if not ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
                return raw
        if not town.ends_with("KA") and not town.ends_with("KE") and not town.ends_with("VE") and not town.ends_with("CHI") and not town.ends_with("KY") and not town.ends_with("NE") and not town.ends_with("IV") and not town.ends_with("Y") and not town.ends_with("TSI"):
            return raw
        ko = _sound(town.to_lower())
        if ko == "":
            return raw
        place_cache[town] = ko
    fields[1] = ko
    for i in range(2,fields.size()):
        var s = fields[i].strip_edges()
        fields[i] = words.get(s.to_upper(),s)
    fields[0] = raw[0]
    return " · ".join(fields)

func _sound(s:String) -> String:
    var out = ""
    while not s.is_empty():
        var onset = 11
        var pair = s.left(2)
        if INITIAL.has(pair) or not VOWELS.has(s[0]):
            var c = pair if INITIAL.has(pair) else s[0]
            if not INITIAL.has(c): return ""
            onset = INITIAL[c]
            s = s.substr(c.length())
        var vowel = 18
        var v = s.left(2) if VOWELS.has(s.left(2)) else s.left(1)
        var tail = 0
        if VOWELS.has(v):
            vowel = VOWELS[v]
            s = s.substr(v.length())
            if not s.is_empty() and FINAL.has(s[0]) and not VOWELS.has(s.substr(1,1)):
                tail = FINAL[s[0]]
                s = s.substr(1)
        out += String.chr(44032+(onset*21+vowel)*28+tail)
    return out

func _hud_refresh():
    hud_tick += 1
    if hud_tick % 10 != 0:
        return
    for id in hud.keys():
        var row = hud[id]
        var n = row[0].get_ref()
        if not is_instance_valid(n):
            hud.erase(id)
        elif n.is_visible_in_tree() and row[2] == "stock":
            var sig = str(n.hits)
            if sig != row[3]:
                row[3] = sig
                n.queue_redraw()


func _speech(raw:String) -> String:
    var k = raw.strip_edges().to_upper()
    k = " ".join(k.replace("’","'").split(" ",false))
    var drop_start = "A SUPPLY DROP IS COMING DOWN. +"
    var drop_end = " SUPPLY TO WHOEVER HOLDS IT"
    if k.begins_with(drop_start) and k.trim_suffix(".").ends_with(drop_end):
        var amount = k.trim_suffix(".").trim_prefix(drop_start).trim_suffix(drop_end)
        if amount.is_valid_int():
            return words.get("RADIO DROP","").replace("{n}",amount)
    var lead = "THEY'RE PINNED DOWN IN FRONT OF US, "
    var phrase = "RADIO PINNED"
    if k.begins_with("THEY'RE BREAKING IN FRONT OF US, "):
        lead = "THEY'RE BREAKING IN FRONT OF US, "
        phrase = "RADIO BREAKING"
    var end = " OF THEM. SAY THE WORD AND WE'LL TAKE THEM"
    if k.begins_with(lead) and k.trim_suffix(".").ends_with(end):
        var count = k.trim_suffix(".").trim_prefix(lead).trim_suffix(end)
        if count.is_valid_int():
            return words.get(phrase,"").replace("{n}",count)
    var bare=k.rstrip("!?., ")
    if words.has("RADIO "+bare):return words["RADIO "+bare]
    for key in [k,k.trim_suffix("!").trim_suffix("."),k.trim_suffix(".")+"!"]:
        if words.has("RADIO "+key): return words["RADIO "+key]
        if words.has(key): return words[key]
    return ""

func _person(raw:String) -> String:
    var t=raw.strip_edges().to_upper()
    var rank=t.get_slice(" ",0)
    if rank in ["PVT","PFC","CPL","SGT","SSG","LT","CPT"] and " " in t:
        var last=t.substr(rank.length()).strip_edges()
        return words.get("SURNAME "+last,last)+" "+words.get(rank,rank)
    return words.get("SURNAME "+t,raw)

func _notice(raw:String,code:int) -> String:
    var a = raw.to_upper().replace("•","·").split("·")
    var who = a[0].strip_edges()
    var status = ""
    if who=="PROMOTED" and a.size()>1:
        status = "PROMOTED"
        who = a[1].strip_edges()
        a = PackedStringArray([who])
    elif who.begins_with("KIA "):
        status = "KIA"
        who = who.substr(4).strip_edges()
    elif code==1 and a.size()>1 and who.get_slice(" ",0) in ["PVT","PFC","CPL","SGT","SSG","LT","CPT"]:
        status = "KIA"
    if status=="":
        var display = _translate(raw)
        return "" if display == raw else display
    who = _person(who)
    var text = words.get(status,status)+"   "+who
    if a.size()>1:
        var role = a[1].strip_edges()
        text += " · "+words.get(role,role)
    for i in range(2,a.size()):
        var more=a[i].strip_edges()
        if not more.is_empty():text+=" · "+_translate(more)
    return text


const COMMAND_KEYS = {11:"SMOKE",12:"GRENADE",90:"HUD ROCKET",15:"AUTO",16:"STAND",17:"CROUCH",18:"PRONE",24:"CLEAR BUILDING",25:"BLOW WALL",1:"SECURE",26:"BOUND",91:"TACTICAL RETREAT",19:"FIRE FREE",20:"RETURN FIRE",21:"HOLD FIRE",30:"POP SMOKE",31:"SHELL"}

func _command_labels(ink,buttons):
    if not buttons is Array: return
    for entry in buttons:
        if not entry is Array or entry.size()<2 or not entry[1] is Rect2: continue
        var id = entry[0]
        if not COMMAND_KEYS.has(id): continue
        var r = entry[1]
        var left = 2 if id in [24,25,1,26] and entry.size()>2 and entry[2]==3 else 22
        var right = 22 if id in [15,16,19,20,21,91] else 2
        var width = minf(r.size.x-left-right,118 if id==91 else 100)
        if id in [11,12,90]:
            left = 25
            width = {11:48,12:60,90:51}[id]
        if width>=25 and r.size.y>=18:
            _caption(ink,Rect2(r.position+Vector2(left,3),Vector2(width,r.size.y-6)),COMMAND_KEYS[id],11)

func _section_labels(n,ink):
    var w = n.size.x
    if w<175 or not n.rows is Array: return
    var title = str(n.head).strip_edges().to_upper()
    var num = title.trim_prefix("SECTION ")
    if title.begins_with("SECTION ") and num.is_valid_int():
        var label = words.get("SECTION NUMBER","").replace("{n}",num)
        var count = words.get("MEN COUNT","").replace("{n}",str(n.count))
        if label!="" and count!="":
            ink.draw_rect(Rect2(9,8,118,16),Color("242429"))
            ink.draw_string(korean,Vector2(14,20),label+"  |  "+count,HORIZONTAL_ALIGNMENT_LEFT,111,11,Color.WHITE)
    var state = str(n.said).strip_edges().to_upper()
    var span = minf(w-132,10+state.length()*7.6)
    if span>18:
        _caption(ink,Rect2(w-12-span,8,span,16),state,10)
    for i in n.rows.size():
        var row = n.rows[i]
        var y = 40+i*20
        if not row is Dictionary or y+8>n.size.y: break
        var rank = str(row.get("rank","")).to_upper()
        _caption(ink,Rect2(28,y-8,n.rank_w+4,16),rank,10)
        var surname=str(row.get("name","")).strip_edges().to_upper()
        var start_x=32+n.rank_w
        var name_width=6+surname.length()*9
        if w>=260 and n.rank_w>0 and start_x+name_width<w-50 and words.has("SURNAME "+surname):
            _caption(ink,Rect2(start_x,y-8,name_width,16),"SURNAME "+surname,11)
        var status = str(row.get("word","")).strip_edges().to_upper()
        var room = w-48-maxf(start_x+name_width,69+surname.length()*8)
        var width = minf(room,8+status.length()*7.8)
        if width>=26:
            _caption(ink,Rect2(w-47-width,y-8,width,16),status,10)

func _gt(ink,b,t,fs=11,align=HORIZONTAL_ALIGNMENT_CENTER):
    if t=="":return
    var label=str(words.get("GEN "+t,t))
    while fs>8 and korean.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>b.size.x-3:fs-=1
    ink.draw_rect(b,Color("111110"))
    var pos=b.position+Vector2(0,round((b.size.y+korean.get_ascent(fs)-korean.get_descent(fs))/2))
    ink.draw_string(korean,pos,label,align,b.size.x,fs,Color("eeeae3"))

func _campaign(p,ink):
    var x=p._panel.position.x
    if p._title()=="MAP GENERATOR":
        _gt(ink,Rect2(x-3,42,110,18),"FRONTLINES",12,HORIZONTAL_ALIGNMENT_LEFT)
        _gt(ink,Rect2(x-3,64,300,34),"MAP GENERATOR",27,HORIZONTAL_ALIGNMENT_LEFT)
    if p._rows_y.has("war"):
        _gt(ink,Rect2(x+24,p._rows_y.war-13,64,18),"THE WAR")
    var keys={"frontai:0":"ECHELON","frontai:1":"CLASSIC","fmode:0":"DEFAULT","fmode:1":"INFANTRY","tab:0":"PRE-MADE MAPS","tab:1":"MAP GENERATOR","side:0":"WEST","side:1":"EAST"}
    for hit in p._hits:
        var b=hit[0]
        var k=hit[1]
        if not keys.has(k):continue
        var left=b.position.x
        var y=b.position.y
        if k.begins_with("side:"):
            _gt(ink,Rect2(left+37,y+7,48,19),keys[k])
        else:_gt(ink,b.grow_individual(-6,-4,-6,-5),keys[k],12)
        if k=="frontai:0":_gt(ink,Rect2(left-1,y-27,106,18),"AI COMMANDER")
        if k=="fmode:0":_gt(ink,Rect2(left-1,y-27,70,18),"THE MODE")
        if k=="fmode:1" and not p._infantry():
            _gt(ink,Rect2(b.end.x+13,y+11,400,18),"THE WHOLE WAR: ARMOUR, ARTILLERY, AIRCRAFT AND ANTI AIR",11,HORIZONTAL_ALIGNMENT_LEFT)
        if k=="side:0":
            _gt(ink,Rect2(left-1,y-27,73,18),"YOUR SIDE")
            if p._side()==0 and p._gen_pick and not p._infantry():
                _gt(ink,Rect2(left,y+45,184,14),"REGULARS IN CAMOUFLAGE",10,HORIZONTAL_ALIGNMENT_LEFT)
                _gt(ink,Rect2(left,y+59,184,14),"WITH THE 2A7V, APC AND M2A3",10,HORIZONTAL_ALIGNMENT_LEFT)

func _generator(n,ink):
    var code=n.code_now()
    if code=="" or n._hits.size()!=12:return
    var mg=load("res://scripts/world/map_gen.gd")
    var st=mg.from_code(code)
    if st==null:return
    var pv=load("res://scripts/ui/map_gen_preview.gd").of(code)
    var x=n._hits[0][0].position.x
    var place=str(pv.get("name","")).to_upper()
    var ko=words.get("GEN "+place,words.get(place,_sound(place.to_lower())))
    if ko!="":_gt(ink,Rect2(x-2,2,minf(maxf(160,place.length()*22),n.size.x-x),31),ko,24,HORIZONTAL_ALIGNMENT_LEFT)
    var summary=[]
    for bit in str(pv.get("line","")).split("·"):
        var t=bit.strip_edges().to_upper()
        var count=t.get_slice(" ",0)
        var unit=t.get_slice(" ",1)
        var labels={"CITY":"도시","CITIES":"도시","TOWN":"마을","TOWNS":"마을","RIVER":"강","RIVERS":"강","INDUSTRY":"공업 지대","WORKS":"공업 지대"}
        summary.append(labels[unit]+" "+count+"개" if labels.has(unit) else words.get("GEN "+t,t.replace("KM","km")))
    _gt(ink,Rect2(x,36,minf(maxf(260,str(pv.get("line","")).length()*7.5),n.size.x-x),18),"  ·  ".join(summary),11,HORIZONTAL_ALIGNMENT_LEFT)
    var rows=n.parts()
    for i in 11:
        var b=rows[i+1][1]
        var v=str(mg.row_value(st,i)).to_upper()
        _gt(ink,Rect2(b.position.x+6,b.position.y+5,79,20),rows[i+1][0])
        if not v.is_valid_int() and words.has("GEN "+v):
            _gt(ink,Rect2(b.end.x-95,b.position.y+5,89,20),v,12,HORIZONTAL_ALIGNMENT_RIGHT)
    _gt(ink,n.plate_rect().grow(-4),"NEW MAP",12)
    var box=n.code_rect()
    _gt(ink,Rect2(box.position-Vector2(1,2),Vector2(33,16)),"CODE",10)
