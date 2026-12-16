extends Node
const BASE = 13
const ENDPOINT = "https://raw.githubusercontent.com/dnjsxoq013-debug/Defilade-Korean-Patch/main/update.json"
const PUB = """-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAvqSswlCLDMlyyUiLYVcf
kOdN1KZa95oHsqOBT/sEPyyu/vqPeC4CULIvY4/dZJRWtJlIGPp8gD+1TPoW4UhE
1fRk9PdnN6fdB6pO4kQosSMKji+yoBad86vI+0kndrtBBKly1CqM3xo+LUyPgPtA
+8i4AbCrpBqqiA2TpKsWxQGOROnO+IMDddbj+5iD0fxLlWHxZe5dS4VYmlw42kqN
yEc/GU5lRvifstRglC3+ySHc7oIYHln46hiQIt4s3ZXYkj9d/nO0cE/cAs0VaDZb
ht4tmCPFJH1TqdvZqAh+HJB6tqqHBiEaCUNCk15YipZz/G8exL0zQFDjE23oST/e
2MsZfqs9ndFbkj7lylfznXv4oPCK2YHC4VneeiojyDKSiuoPxhtb7kV9/a4CWcFO
m0IDrt71IX8sXNi3fI8O3K7KSmiG2DA37cU89VSwQYsjUTWpwkbbMwpaT4RrkERf
LCB8oD+8UluL4w6FpA4a+nXy6rbpedvzNiIxr+M9WnDpAgMBAAE=
-----END PUBLIC KEY-----
"""
const PREFIX = "user://ssm_ko_code_"
var current = BASE
var slot = -1
var impl
var http
var active = false

func _compile(src):
    var gd = GDScript.new()
    gd.source_code = src
    if gd.reload() != OK or not gd.can_instantiate() or gd.get_instance_base_type() != &"Node":
        return null
    var methods = {}
    for m in gd.get_script_method_list():
        methods[m.name] = m.args.size()
    if methods.get(&"_mod_init") != 1 or methods.get(&"_mod_unload") != 0:
        return null
    return gd

func _verify(raw, floor_rev):
    if raw.is_empty() or raw.length()>1048576: return {}
    var parser = JSON.new()
    if parser.parse(raw)!=OK: return {}
    var data = parser.data
    if not data is Dictionary: return {}
    var rev = data.get("revision")
    var code = data.get("source")
    var sig = data.get("signature")
    if typeof(rev) not in [TYPE_INT,TYPE_FLOAT] or rev<=floor_rev or rev>99999999 or rev!=floor(rev): return {}
    if not code is String or not sig is String or sig.length()!=512: return {}
    var key = CryptoKey.new()
    if key.load_from_string(PUB,true)!=OK: return {}
    var digest = ("ssm_korean/1\n%d\n" % int(rev) + code).sha256_buffer()
    if not Crypto.new().verify(HashingContext.HASH_SHA256,digest,Marshalls.base64_to_raw(sig),key): return {}
    var gd = _compile(code)
    if gd==null: return {}
    return {"rev":int(rev),"gd":gd}

func _file(i):
    return PREFIX+str(i)+".json"

func _select():
    var chosen = null
    for i in 2:
        if not FileAccess.file_exists(_file(i)): continue
        var candidate = _verify(FileAccess.get_file_as_string(_file(i)),current)
        if candidate.is_empty(): continue
        current = candidate.rev
        slot = i
        chosen = candidate.gd
    return chosen

func _mod_init(api):
    var gd = _select()
    if gd==null:
        gd = _compile(FileAccess.get_file_as_string(api.mod_dir.path_join("main.gd")))
    if gd==null: return
    impl = gd.new()
    add_child(impl)
    impl._mod_init(api)
    active = true
    api.log_info("Korean code revision %d" % current)
    call_deferred("_check")

func _check():
    if not active or FileAccess.file_exists("user://ssm_ko_disable_code_updates"): return
    http = HTTPRequest.new()
    http.timeout = 10
    http.max_redirects = 0
    http.body_size_limit = 1048576
    add_child(http)
    http.request_completed.connect(_done)
    if http.request(ENDPOINT)!=OK: http.queue_free()

func _done(result,status,_headers,body):
    http.queue_free()
    if active and result==HTTPRequest.RESULT_SUCCESS and status==200:
        _stage(body.get_string_from_utf8())

func _stage(raw):
    var update = _verify(raw,current)
    if update.is_empty(): return false
    var dst = _file(1 if slot==0 else 0)
    var tmp = dst+".tmp"
    var f = FileAccess.open(tmp,FileAccess.WRITE)
    if f==null: return false
    f.store_string(raw)
    f.close()
    if FileAccess.get_file_as_string(tmp)!=raw: return false
    if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(dst))!=OK: return false
    print("[SSM KO] Signed revision ",update.rev," ready for next launch")
    return true

func _mod_unload():
    active = false
    if is_instance_valid(http): http.cancel_request()
    if is_instance_valid(impl): impl._mod_unload()