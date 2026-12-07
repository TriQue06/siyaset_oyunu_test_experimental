extends Node
## Autoload (singleton). Oda kurma/katılma, oyuncu listesi senkronizasyonu,
## lobi sahipliği devri, lobi ayarları (seçim barajı, parti kurma süresi) ve
## oyunu başlatma (herkesi Parti Kurulum sahnesine geçirme) mantığını yönetir.
##
## KURALLAR:
## - Oda kodu: 5 haneli, sadece büyük İngilizce harf (A-Z), rakam yok.
## - Lobi sahipliği başka bir oyuncuya devredilebilir; kod bundan etkilenmez,
##   aynı kalır.
## - Host OLMAYAN bir lobi sahibi ayrılırsa oda kapanmaz, sahiplik host'a
##   geçer. HOST ayrılırsa oda kapanır: tüm oyun durumu host'ta yaşadığı ve
##   röle sunucusu oyunu çalıştırmadığı için devralınamaz; herkes oda
##   ekranına sebebiyle birlikte döner.
## - Oyun başladıktan sonra odaya katılınamaz. Oyun sırasında ayrılan oyuncu
##   sıradan/meclisten/hükümet süreçlerinden çıkarılır (CardManager.remove_player).
## - "is_host" = bu instance'ın ENet SUNUCUSU olması (her zaman ilk kurucu,
##   peer id 1). "owner_id" = LOBİ SAHİBİ rolü — devredilebilir, host'tan
##   BAĞIMSIZ bir kavramdır (devredilirse host olmayan bir istemci sahip
##   olabilir). Sadece host, ağ üzerinden gerçek yayın (authority RPC)
##   yapabildiği için, host-olmayan bir sahibin ayar değiştirmesi/sahiplik
##   devretmesi/oyunu başlatması gibi işlemler önce host'a "any_peer" RPC ile
##   İSTEK olarak gider, host isteği sahiplik kontrolünden geçirip uygular ve
##   sonra authority RPC ile herkese yayınlar.
##
## Bağlantı, CGNAT / statik IP olmayan oyuncular için de çalışsın diye ham
## ENet yerine internete açık bir WebSocket RÖLE sunucusu (relay-server/)
## üzerinden kuruluyor (bkz. scripts/relay_multiplayer_peer.gd). Host ve
## katılan herkes bu ortak röle adresine bağlanır; oda kodu eşleştirmeyi
## sunucu tarafında yapar, IP bilmeye gerek kalmaz.

signal room_created(code: String)
signal join_failed(reason: String)
signal connection_error(reason: String)
signal join_succeeded
signal player_list_updated
signal room_closed(reason: String)
signal settings_updated
signal game_started
signal party_setup_finished
## Bağlantı sürerken kullanıcıya gösterilecek ara bilgi (örn. sunucu uyanıyor).
signal connection_status(text: String)

## Varsayılan röle sunucusu. Kodu değiştirmeden başka bir sunucu kullanmak
## için (öncelik sırasıyla):
##   1. komut satırı:   godot -- --relay=wss://ornek.com
##   2. ortam değişkeni: PGM_RELAY_URL=wss://ornek.com
##   3. proje ayarı:     siyaset/network/relay_url
const DEFAULT_RELAY_URL := "wss://siyaset-oyunu-test-experimental.onrender.com"
const RELAY_KEEP_ALIVE_SEC := 240.0
const RELAY_URL_SETTING := "siyaset/network/relay_url"

enum Stage { LOBBY, PARTY_SETUP, IN_GAME }

const RelayMultiplayerPeerScript := preload("res://scripts/relay_multiplayer_peer.gd")

const MAX_PLAYERS := 8
## TEST AMAÇLI 2'ye düşürüldü (tasarım gereği asıl değer 3). Tek başına
## birden fazla instance açıp hızlı deneme yapabilmek için — yayına
## alınmadan önce tekrar 3 yapılmalı.
const MIN_PLAYERS_TO_START := 2

const THRESHOLD_MIN := 0.0
const THRESHOLD_MAX := 10.0
const THRESHOLD_STEP := 0.5
const THRESHOLD_DEFAULT := 0.0

# Parti kurulum süresi seçenekleri (saniye). 0 = SINIRSIZ (süre yok, sadece
# herkes hazır verince başlar). Sadece bu değerler geçerlidir.


var room_code: String = ""
var is_host: bool = false
## ÇEVRİM DIŞI: ağ yok, oda kodu yok, sadece bu cihaz ve botlar.
var offline_mode: bool = false
var owner_id: int = 1
var local_player_name: String = "Oyuncu"
# peer_id -> {"name": String}
var players: Dictionary = {}

# --- Lobi ayarları (lobi sahibi yetkili, tüm oyunculara senkronize) ---
var election_threshold: float = THRESHOLD_DEFAULT
## Oyun süresi: seçimler kaç turda bir ve kaç seçim olacak (bkz. GameRules.configure).
var election_interval: float = GameRules.DEFAULT_ELECTION_INTERVAL
## Her oyun için rastgele ülke, il yoğunluğu, vekil sayıları ve tur kuralları.
const WORLD_DEFAULTS := {"presidential": 0, "province_scale": 1.0, "province_seats": 300, "national_seats": 0, "turn_seconds": 90, "start_year": GameRules.DEFAULT_START_YEAR}
const WORLD_OPTIONS := {"presidential": [0, 1], "province_scale": [0.75, 1.0, 1.25], "province_seats": [0, 50, 100, 150, 200, 250, 300, 350, 400, 450, 500, 550, 600, 650, 700, 750], "national_seats": [0, 50, 100, 150, 200, 250, 300, 350, 400, 450, 500, 550, 600], "turn_seconds": [60, 90, 120], "start_year": [GameRules.START_YEAR_MIN, GameRules.START_YEAR_MAX]}
## Seçenek listesi yerine [en az, en çok] aralığı olan ayarlar (tam sayı).
const WORLD_RANGES := ["start_year"]

## Ayar değeri geçerli mi (liste üyeliği ya da aralık).
static func world_option_valid(key: String, value: Variant) -> bool:
	if not WORLD_OPTIONS.has(key):
		return false
	var options: Array = WORLD_OPTIONS[key]
	if WORLD_RANGES.has(key):
		return value is int and int(value) >= int(options[0]) and int(value) <= int(options[1])
	return options.has(value)
var world_settings: Dictionary = WORLD_DEFAULTS.duplicate()
var vote_timeout: int = 30
const VOTE_TIME_OPTIONS := [15, 30, 45]

var election_count: int = GameRules.DEFAULT_ELECTION_COUNT
## HARİTA TOHUMU (lobi ayarı): "" = her oyunda rastgele. Aynı tohum her zaman
## aynı ülkeyi üretir. Oyundaki tohum ESC menüsünde görünür ve kopyalanabilir.
const MAP_SEED_MAX_DIGITS := 9
var map_seed: String = ""
## Bu oyunun kesinleşmiş harita tohumu (oyun başlarken belirlenir; 0 = henüz yok).
var game_map_seed: int = 0

## OYUNDAN DÜŞEN OYUNCU: "bot" (varsayılan) yerine bot oynar, "passive" ise
## sırası kendiliğinden geçer, oylarda çekimser kalır. Lobi sahibi değiştirir.
## Oyuncu aynı cihazdan (aynı UID) yeniden katılınca kaldığı yerden devam eder.
const AWAY_BOT := "bot"
const AWAY_PASSIVE := "passive"
var away_mode: String = AWAY_BOT

func set_away_mode(value: String) -> void:
	if not is_local_owner() or not [AWAY_BOT, AWAY_PASSIVE].has(value):
		return
	if is_host:
		away_mode = value
		if room_code != "":
			_sync_away_mode.rpc(away_mode)
		settings_updated.emit()
	else:
		_request_set_away_mode.rpc_id(1, value)

@rpc("any_peer", "reliable")
func _request_set_away_mode(value: String) -> void:
	if not is_host or multiplayer.get_remote_sender_id() != owner_id or not [AWAY_BOT, AWAY_PASSIVE].has(value):
		return
	away_mode = value
	_sync_away_mode.rpc(away_mode)
	settings_updated.emit()

@rpc("authority", "reliable")
func _sync_away_mode(value: String) -> void:
	away_mode = value
	settings_updated.emit()

## MODLAR (0.0.354): lobide etkin modların anahtarları ("<id>@<sürüm>").
## Oda sahibi seçer; bir mod ancak odadaki BÜTÜN insan oyuncularda aynı
## sürümüyle yüklüyse etkinleşir. Her oyuncunun yüklü modları players[id]["mods"]
## içinde (oyuncu listesiyle herkese gider). Aynı modun yalnız bir sürümü etkin olur.
var active_mods: Array = []

## Bu modu (anahtar) yüklemiş olmayan insan oyuncuların adları.
func mod_missing_players(key: String) -> Array:
	var out: Array = []
	for peer_id in players.keys():
		if is_bot(int(peer_id)):
			continue
		if not (players[peer_id].get("mods", []) as Array).has(key):
			out.append(String(players[peer_id].get("name", "?")))
	return out

func set_mod_active(key: String, on: bool) -> void:
	if not is_local_owner() or stage != Stage.LOBBY:
		return
	if is_host:
		_apply_mod_active(key, on)
	else:
		_request_mod_active.rpc_id(1, key, on)

@rpc("any_peer", "reliable")
func _request_mod_active(key: String, on: bool) -> void:
	if is_host and multiplayer.get_remote_sender_id() == owner_id and stage == Stage.LOBBY:
		_apply_mod_active(key, on)

func _apply_mod_active(key: String, on: bool) -> void:
	var mods := active_mods.duplicate()
	var id := key.get_slice("@", 0)
	# Aynı modun başka sürümü etkinse onun yerine geçer.
	mods = mods.filter(func(k): return String(k).get_slice("@", 0) != id)
	if on:
		if not mod_missing_players(key).is_empty():
			settings_updated.emit()
			return
		mods.append(key)
	_set_active_mods(mods)

## Host: kimsenin eksik modu etkin kalmasın (yeni oyuncu katıldı, biri modlarını yeniledi).
func _prune_active_mods() -> void:
	var mods := active_mods.filter(func(k): return mod_missing_players(String(k)).is_empty())
	if mods.size() != active_mods.size():
		_set_active_mods(mods)

func _set_active_mods(mods: Array) -> void:
	mods.sort()
	active_mods = mods
	PartyPresets.rebuild_icons()
	if room_code != "" and multiplayer.multiplayer_peer != null and is_host:
		_sync_active_mods.rpc(active_mods)
	settings_updated.emit()

@rpc("authority", "reliable")
func _sync_active_mods(mods: Array) -> void:
	active_mods = mods
	PartyPresets.rebuild_icons()
	settings_updated.emit()

## Mod klasörü yeniden tarandı: bu oyuncunun yüklü modları odaya bildirilir.
func refresh_my_mods() -> void:
	ContentPacks.scan()
	var keys := ContentPacks.installed_keys()
	var me := multiplayer.get_unique_id()
	if is_host or room_code == "":
		if players.has(me):
			players[me]["mods"] = keys
		_prune_active_mods()
		PartyPresets.rebuild_icons()
		_broadcast_player_list()
		settings_updated.emit()
	else:
		_request_report_mods.rpc_id(1, keys)

@rpc("any_peer", "reliable")
func _request_report_mods(keys: Array) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not is_host or not players.has(sender):
		return
	players[sender]["mods"] = keys
	_prune_active_mods()
	_broadcast_player_list()

## BOT PARA ZAYIFLATMASI: botlar her tur başında ve bağış kampanyası kartlarından
## bu kadar AZ para alır (lobi kuralı; 0 = kapalı). Gerçek oyuncuları ve
## yerine bot oynayan düşmüş oyuncuyu etkilemez.
const BOT_FUNDS_PENALTY_OPTIONS := [0.0, 5.0, 10.0]
const BOT_FUNDS_PENALTY_DEFAULT := 5.0
var bot_funds_penalty: float = BOT_FUNDS_PENALTY_DEFAULT

func set_bot_funds_penalty(value: float) -> void:
	if not is_local_owner() or not BOT_FUNDS_PENALTY_OPTIONS.has(value):
		return
	if is_host:
		bot_funds_penalty = value
		if room_code != "":
			_sync_bot_funds_penalty.rpc(bot_funds_penalty)
		settings_updated.emit()
	else:
		_request_set_bot_funds_penalty.rpc_id(1, value)

@rpc("any_peer", "reliable")
func _request_set_bot_funds_penalty(value: float) -> void:
	if not is_host or multiplayer.get_remote_sender_id() != owner_id or not BOT_FUNDS_PENALTY_OPTIONS.has(value):
		return
	bot_funds_penalty = value
	_sync_bot_funds_penalty.rpc(bot_funds_penalty)
	settings_updated.emit()

@rpc("authority", "reliable")
func _sync_bot_funds_penalty(value: float) -> void:
	bot_funds_penalty = value
	settings_updated.emit()

## Oyundan düşmüş (bağlantısı kopmuş) oyuncu mu?
func is_away(peer_id: int) -> bool:
	return bool(players.get(peer_id, {}).get("away", false))

## Bu oyuncunun hamlelerini yapay zekâ mı yapıyor? (bot ya da bot modunda düşmüş oyuncu)
func is_ai_controlled(peer_id: int) -> bool:
	return is_bot(peer_id) or (is_away(peer_id) and away_mode == AWAY_BOT)

## Pasif modda düşmüş oyuncu: sırası geçer, oyu çekimser.
func is_passive_away(peer_id: int) -> bool:
	return is_away(peer_id) and away_mode == AWAY_PASSIVE

## KALICI OYUNCU KİMLİĞİ: cihazda bir kez üretilir, odaya katılırken gönderilir.
## Oyundan düşen oyuncu aynı kimlikle dönünce eski yerine oturur.
const UID_PATH := "user://player_uid.cfg"
var player_uid: String = ""

func _load_player_uid() -> void:
	var config := ConfigFile.new()
	if config.load(UID_PATH) == OK:
		player_uid = String(config.get_value("player", "uid", ""))
	if player_uid == "":
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		player_uid = "%08x%08x%08x" % [rng.randi(), rng.randi(), Time.get_ticks_usec() & 0xffffffff]
		config.set_value("player", "uid", player_uid)
		config.save(UID_PATH)

## SAYIM YÖNTEMİ (anayasa değişikliğiyle değişir; yeni oyunda D'Hondt).
const DEFAULT_SEAT_METHOD := "dhondt"
var seat_method: String = DEFAULT_SEAT_METHOD

func reset_seat_method() -> void:
	seat_method = DEFAULT_SEAT_METHOD
	ElectionModel.seat_method = seat_method

func _set_seat_method(method: String) -> void:
	if not ElectionModel.SEAT_METHODS.has(method):
		return
	seat_method = method
	ElectionModel.seat_method = method

## Lobide sayım yöntemi (oda sahibi).
func set_seat_method(method: String) -> void:
	if not is_local_owner() or not ElectionModel.SEAT_METHODS.has(method):
		return
	if is_host or room_code == "":
		_set_seat_method(method)
		if room_code != "":
			_sync_seat_method.rpc(seat_method)
		settings_updated.emit()
	else:
		_request_seat_method.rpc_id(1, method)

@rpc("any_peer", "reliable")
func _request_seat_method(method: String) -> void:
	if is_host and multiplayer.get_remote_sender_id() == owner_id and ElectionModel.SEAT_METHODS.has(method):
		_set_seat_method(method)
		_sync_seat_method.rpc(seat_method)
		settings_updated.emit()

@rpc("authority", "reliable")
func _sync_seat_method(method: String) -> void:
	_set_seat_method(method)
	settings_updated.emit()


var _pending_code: String = ""
var _has_synced_once: bool = false
var _closing: bool = false
var _connect_error_reported: bool = false

## Sadece host'ta anlamlı: oda şu an hangi aşamada.
var stage: int = Stage.LOBBY
## Oda kapanınca sebebi; oda ekranı açılınca gösterilir.
var last_close_reason: String = ""

func _ready() -> void:
	_load_player_uid()
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	room_closed.connect(_on_room_closed_any)
	_wake_relay()
	# Ücretsiz sunucu ~15 dk boyunca yeni HTTP isteği gelmezse uykuya geçiyor;
	# WebSocket trafiği bunu engellemiyor ve oyun ortasında (~15. tur) bağlantı
	# kopuyordu. Odadayken birkaç dakikada bir HTTP isteğiyle uyanık tutulur.
	if DisplayServer.get_name() != "headless":
		var keep_alive := Timer.new()
		keep_alive.wait_time = RELAY_KEEP_ALIVE_SEC
		keep_alive.autostart = true
		keep_alive.timeout.connect(func():
			if room_code != "":
				_wake_relay())
		add_child(keep_alive)

## Oyun açılır açılmaz röle sunucusuna basit bir HTTP isteği atar. Ücretsiz
## sunucu kullanılmayınca uyuyor ve uyanması 30-60 sn sürüyor; oyuncu menüde
## adını girip "Oda Kur"a basana kadar sunucu büyük ölçüde uyanmış olur.
## Sonuç önemsiz (hata da olsa sessizce yok sayılır). Headless testlerde atlanır.
func _wake_relay() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var url := relay_url().replace("wss://", "https://").replace("ws://", "http://")
	var request := HTTPRequest.new()
	request.timeout = 90.0
	add_child(request)
	request.request_completed.connect(func(_result, _code, _headers, _body): request.queue_free())
	if request.request(url) != OK:
		request.queue_free()

static func relay_url() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--relay="):
			return arg.substr("--relay=".length())
	var env := OS.get_environment("PGM_RELAY_URL")
	if env != "":
		return env
	return str(ProjectSettings.get_setting(RELAY_URL_SETTING, DEFAULT_RELAY_URL))

## Oda nerede kapanırsa kapansın (oyun ekranı, parti kurulum, hükümet kurma…)
## oyuncu oda ekranına döner; eskiden sadece oda lobisi bunu dinlediği için
## oyun ortasında host ayrılınca diğerleri ölü bir ekranda kalıyordu.
func _on_room_closed_any(reason: String) -> void:
	last_close_reason = reason
	var scene := get_tree().current_scene
	var path: String = scene.scene_file_path if scene != null else ""
	if path in ["res://scenes/RoomLobby.tscn", "res://scenes/Lobby.tscn"]:
		return
	get_tree().change_scene_to_file.call_deferred("res://scenes/Lobby.tscn")

## 0.0.393: "birkaç dk sürebilir" notu kaldırıldı; durum "Oda kuruluyor..." kalır.
func _on_relay_connecting_slow() -> void:
	pass

static func snap_threshold(value: float) -> float:
	value = clampf(value, THRESHOLD_MIN, THRESHOLD_MAX)
	return round(value / THRESHOLD_STEP) * THRESHOLD_STEP

## AKTİF BİR OYUN YOK MU? (örn. bir sahne editörde tek başına çalıştırılıyor)
## DİKKAT: çevrim dışı oyun AKTİF bir oyundur — oda kodu boş olsa da burada
## false döner. "RPC atma" kararı için room_code == "" bakmaya devam edilir;
## bu fonksiyon "oyun mantığını hiç çalıştırma" kararı içindir.
func is_standalone_preview() -> bool:
	return room_code == "" and not offline_mode

## ÇEVRİM DIŞI MOD: röle sunucusu, oda kodu ve katılma yok. Ağ peer'i hiç
## kurulmaz; oyun tamamen bu cihazda döner (CardManager._is_local_only()
## zaten room_code == "" olduğunda yerel çalışır). Sadece bot eklenebilir.
func start_offline(player_name: String, notify: bool = true) -> void:
	_reset_state()
	offline_mode = true
	local_player_name = player_name if player_name != "" else L.t("Oyuncu")
	# OfflineMultiplayerPeer: ağ yok ama bu instance "sunucu" sayılır, unique_id
	# 1 olur ve RPC'ler kimseye gitmez. Böylece host tarafındaki tüm yerel
	# mantık (bot ekleme, oyunu başlatma, CardManager) olduğu gibi çalışır.
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_host = true
	room_code = ""
	map_seed = ""
	game_map_seed = 0
	reset_seat_method()
	election_threshold = THRESHOLD_DEFAULT
	election_interval = GameRules.DEFAULT_ELECTION_INTERVAL
	election_count = GameRules.DEFAULT_ELECTION_COUNT
	vote_timeout = 30
	_apply_world_settings(WORLD_DEFAULTS)
	GameRules.configure(election_interval, election_count)
	players.clear()
	owner_id = multiplayer.get_unique_id()
	players[owner_id] = {"name": local_player_name, "mods": ContentPacks.installed_keys()}
	player_list_updated.emit()
	if notify:
		room_created.emit("")

## Röle sunucusu üzerinden bir oda kurar (bu oyuncu host + lobi sahibi olur).
## Sonuç asenkrondur: başarılı olursa room_created(code), olmazsa
## connection_error(reason) sinyali yayınlanır.
func create_room(player_name: String) -> void:
	offline_mode = false
	local_player_name = player_name if player_name != "" else L.t("Host")
	is_host = true
	room_code = ""
	_closing = false
	map_seed = ""
	away_mode = AWAY_BOT
	bot_funds_penalty = BOT_FUNDS_PENALTY_DEFAULT
	reset_seat_method()
	election_threshold = THRESHOLD_DEFAULT
	election_interval = GameRules.DEFAULT_ELECTION_INTERVAL
	election_count = GameRules.DEFAULT_ELECTION_COUNT
	vote_timeout = 30
	_apply_world_settings(WORLD_DEFAULTS)
	GameRules.configure(election_interval, election_count)
	players.clear()
	var peer := RelayMultiplayerPeerScript.new()
	_connect_error_reported = false
	peer.room_created.connect(_on_relay_room_created)
	peer.room_error.connect(_on_relay_error)
	peer.connecting_slow.connect(_on_relay_connecting_slow)
	# SceneMultiplayer, atama anında peer'in en azindan "connecting" durumunda
	# olmasini zorunlu tutuyor; o yuzden once baglanmayi baslatip (durumu
	# CONNECTING'e cekip) sonra multiplayer_peer'a atiyoruz.
	peer.start_create_room(relay_url(), local_player_name)
	multiplayer.multiplayer_peer = peer

func _on_relay_room_created(code: String) -> void:
	if not is_host or room_code != "":
		return
	room_code = code
	owner_id = multiplayer.get_unique_id()
	players[owner_id] = {"name": local_player_name, "mods": ContentPacks.installed_keys()}
	room_created.emit(room_code)
	player_list_updated.emit()

func _on_relay_error(reason: String) -> void:
	if _connect_error_reported:
		return
	if is_host and room_code == "":
		_connect_error_reported = true
		multiplayer.multiplayer_peer = null
		is_host = false
		connection_error.emit(reason)
	elif not is_host and not _has_synced_once:
		_connect_error_reported = true
		multiplayer.multiplayer_peer = null
		join_failed.emit(reason)

## Röle sunucusu üzerinden, verilen 5 haneli oda koduna katılmayı dener.
func join_room(code: String, player_name: String) -> void:
	offline_mode = false
	local_player_name = player_name if player_name != "" else L.t("Oyuncu")
	_pending_code = code.to_upper()
	room_code = _pending_code
	_has_synced_once = false
	_closing = false
	is_host = false
	var peer := RelayMultiplayerPeerScript.new()
	_connect_error_reported = false
	peer.room_error.connect(_on_relay_error)
	peer.connecting_slow.connect(_on_relay_connecting_slow)
	peer.start_join_room(relay_url(), _pending_code, local_player_name)
	multiplayer.multiplayer_peer = peer

## Oyuncu kendi isteğiyle odadan ayrılır. Ayrılan kişi lobi sahibiyse
## (host tarafında bu durum peer_disconnected ile algılanıp odanın tamamen
## kapatılmasına yol açar; bu fonksiyon sadece kendi bağlantımızı kapatır).
func leave_room() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	_reset_state()

## ESC menüsündeki "Oyundan Ayrıl": oyuncu odadan düzgünce çıkar ve ana menüye
## döner. Host OLMAYAN oyuncu ayrılınca host bunu peer_disconnected ile görür
## ve oyunu ona uyarlar (sıradan/meclisten/oylamadan/hükümetten çıkarır, bkz.
## CardManager.remove_player). HOST ayrılırsa oyun durumu onda yaşadığı için
## oda kapanır; diğerlerine önce sebep bildirilir.
func leave_game() -> void:
	if room_code != "" and is_host and multiplayer.multiplayer_peer != null:
		_closing = true
		_notify_room_closed.rpc(L.t("Oda sahibi oyundan ayrıldı, oda kapatıldı."))
		# RPC'nin ağa çıkması için birkaç kare bekle.
		for i in 3:
			await get_tree().process_frame
	leave_room()
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")
	# Eski oyun ekranı gittikten sonra yerel oyun durumunu temizle.
	await get_tree().process_frame
	await get_tree().process_frame
	CardManager.abandon_game()
	GovernmentManager.reset()
	PartyManager.parties = {}

# --- Botlar (sadece lobide, sahip ekler/çıkarır; host oynatır: BotManager) ---

## Gerçek peer id'leriyle çakışmasın diye çok büyük sayılardan geriye doğru.
const BOT_ID_BASE := 2000000000

func is_bot(peer_id: int) -> bool:
	return bool(players.get(peer_id, {}).get("bot", false))

func bot_ids() -> Array:
	var ids: Array = []
	for peer_id in players.keys():
		if is_bot(peer_id):
			ids.append(peer_id)
	return ids

## Lobi kartlarının sırası: önce insanlar (katılma sırasıyla), sonra botlar.
## Botlar varken bir oyuncu katılırsa botlar otomatik olarak bir sonraki
## karta kayar.
func lobby_order() -> Array:
	var humans: Array = []
	var bots: Array = []
	for peer_id in players.keys():
		if is_bot(peer_id):
			bots.append(peer_id)
		else:
			humans.append(peer_id)
	return humans + bots

func add_bot() -> void:
	if not is_local_owner():
		return
	if is_host or room_code == "":
		_apply_add_bot()
	else:
		_request_add_bot.rpc_id(1)

func remove_bot(peer_id: int) -> void:
	if not is_local_owner():
		return
	if is_host or room_code == "":
		_apply_remove_bot(peer_id)
	else:
		_request_remove_bot.rpc_id(1, peer_id)

func _apply_add_bot() -> void:
	if players.size() >= MAX_PLAYERS or stage != Stage.LOBBY:
		return
	players[_free_bot_id()] = {"name": "", "bot": true}
	_renumber_bots()
	_broadcast_player_list()

func _apply_remove_bot(peer_id: int) -> void:
	if not is_bot(peer_id) or stage != Stage.LOBBY:
		return
	players.erase(peer_id)
	_renumber_bots()
	_broadcast_player_list()

## KONGRE: başkanlığı kaybeden oyuncunun yerine partiyi yönetecek bot başkan
## oyuna girer (bkz. CardManager kongre sonucu).
func add_leader_bot(leader_name: String) -> int:
	var id := _free_bot_id()
	players[id] = {"name": leader_name, "bot": true}
	_broadcast_player_list()
	return id

func remove_leader_bot(peer_id: int) -> void:
	if not is_bot(peer_id):
		return
	players.erase(peer_id)
	_broadcast_player_list()

## Kullanılmayan en küçük bot id'si. Id'ler sabit kalır; görünen AD adaptiftir.
func _free_bot_id() -> int:
	var index := 1
	while players.has(BOT_ID_BASE - index):
		index += 1
	return BOT_ID_BASE - index

## BOT ADLARI ADAPTİF: botlar her zaman 1..N diye numaralanır. Bot 5 varken
## Bot 3 ve Bot 4 silinirse Bot 5, Bot 3 olur — arada boşluk kalmaz.
## Kullanıcının elle verdiği ad (parti kurma ekranı) varsa dokunulmaz.
func _renumber_bots() -> void:
	var index := 0
	for peer_id in players.keys():
		if not is_bot(peer_id):
			continue
		index += 1
		var entry: Dictionary = players[peer_id]
		var current := String(entry.get("name", ""))
		if current == "" or current.begins_with("Bot "):
			entry["name"] = L.t("Bot %d") % index
			players[peer_id] = entry

## Lobiden oyuncu atma: sadece lobi sahibi, sadece LOBİ aşamasında ve kendisi
## dışında birini atabilir. Bot ise sadece listeden silinir; insan oyuncuya
## önce sebep bildirilir, sonra ağ bağlantısı kesilir.
func kick_player(peer_id: int) -> void:
	if not is_local_owner() or peer_id == owner_id or stage != Stage.LOBBY:
		return
	if is_bot(peer_id):
		remove_bot(peer_id)
		return
	if is_host:
		_apply_kick(peer_id)
	else:
		_request_kick.rpc_id(1, peer_id)

func _apply_kick(peer_id: int) -> void:
	if stage != Stage.LOBBY or peer_id == owner_id or not players.has(peer_id):
		return
	if is_bot(peer_id):
		_apply_remove_bot(peer_id)
		return
	players.erase(peer_id)
	_broadcast_player_list()
	if multiplayer.multiplayer_peer == null:
		return
	_notify_kicked.rpc_id(peer_id)
	# Bildirimin ağa çıkması için birkaç kare bekleyip bağlantıyı kesiyoruz.
	for i in 3:
		await get_tree().process_frame
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)

@rpc("any_peer", "reliable")
func _request_kick(peer_id: int) -> void:
	if is_host and multiplayer.get_remote_sender_id() == owner_id:
		_apply_kick(peer_id)

@rpc("authority", "reliable")
func _notify_kicked() -> void:
	_reset_state()
	room_closed.emit("Oda sahibi seni lobiden çıkardı.")

func _broadcast_player_list() -> void:
	if room_code != "" and multiplayer.multiplayer_peer != null:
		_sync_player_list.rpc(players, owner_id, election_threshold, election_interval, election_count, vote_timeout)
		_sync_world_settings.rpc(world_settings)
		_sync_map_seed.rpc(map_seed)
		_sync_bot_funds_penalty.rpc(bot_funds_penalty)
		_sync_active_mods.rpc(active_mods)
	player_list_updated.emit()

@rpc("any_peer", "reliable")
func _request_add_bot() -> void:
	if is_host and multiplayer.get_remote_sender_id() == owner_id:
		_apply_add_bot()

@rpc("any_peer", "reliable")
func _request_remove_bot(peer_id: int) -> void:
	if is_host and multiplayer.get_remote_sender_id() == owner_id:
		_apply_remove_bot(peer_id)

## Lobi sahipliği rolü — ağ host'u olup olmamasından BAĞIMSIZDIR.
func is_local_owner() -> bool:
	return multiplayer.get_unique_id() == owner_id

## Lobi sahipliğini başka bir oyuncuya devreder. Sadece mevcut sahip çağırabilir.
## Oda kodu bu işlemden ETKİLENMEZ, aynı kalır.
func transfer_ownership(new_owner_id: int) -> void:
	if not is_local_owner():
		return
	if not players.has(new_owner_id) or is_bot(new_owner_id):
		return
	if is_host:
		owner_id = new_owner_id
		_sync_player_list.rpc(players, owner_id, election_threshold, election_interval, election_count, vote_timeout)
		_sync_world_settings.rpc(world_settings)
		_sync_map_seed.rpc(map_seed)
		_sync_bot_funds_penalty.rpc(bot_funds_penalty)
		player_list_updated.emit()
	else:
		_request_transfer_ownership.rpc_id(1, new_owner_id)

## ANAYASA DEĞİŞİKLİĞİ: meclis 2/3 çoğunlukla kabul ettiyse oyunun kuralları
## değişir. Lobi ayarından farkı: oyun İÇİNDE, oylamayla ve sahiplik aranmadan
## uygulanır (host yazar, herkese senkronlanır).
func apply_constitution(payload: Dictionary) -> void:
	var local_only := room_code == ""
	if not is_host and not local_only:
		return
	election_threshold = snap_threshold(float(payload.get("threshold", election_threshold)))
	election_interval = GameRules.snap_interval(float(payload.get("interval", election_interval)))
	GameRules.configure(election_interval, election_count)
	_set_seat_method(String(payload.get("seat_method", seat_method)))
	if payload.has("presidential") or payload.has("province_seats") or payload.has("national_seats"):
		var world := world_settings.duplicate()
		for key in ["province_seats", "national_seats", "presidential"]:
			if payload.has(key) and (WORLD_OPTIONS[key] as Array).has(int(payload[key])):
				world[key] = int(payload[key])
		if seats_valid(world):
			_apply_world_settings(world)
			if not local_only:
				_sync_world_settings.rpc(world_settings)
	if not local_only:
		_sync_settings.rpc(election_threshold, election_interval, election_count, vote_timeout)
		_sync_seat_method.rpc(seat_method)
	settings_updated.emit()

## Seçim barajını (%) ayarlar. Sadece mevcut lobi sahibi çağırabilir.
## value 0-10 arasına ve 0.5'in katlarına yuvarlanır.
func set_election_threshold(value: float) -> void:
	if not is_local_owner():
		return
	var snapped := snap_threshold(value)
	if is_host:
		election_threshold = snapped
		_sync_settings.rpc(election_threshold, election_interval, election_count, vote_timeout)
		settings_updated.emit()
	else:
		_request_set_threshold.rpc_id(1, snapped)

## Oyun süresini ayarlar: seçimler kaç turda bir ve kaç seçim olacak. Sadece
## mevcut lobi sahibi çağırabilir.
func set_game_length(interval: float, count: int) -> void:
	if not is_local_owner():
		return
	interval = GameRules.snap_interval(interval)
	count = clampi(count, GameRules.ELECTION_COUNT_MIN, GameRules.ELECTION_COUNT_MAX)
	if is_host:
		election_interval = interval
		election_count = count
		GameRules.configure(election_interval, election_count)
		_sync_settings.rpc(election_threshold, election_interval, election_count, vote_timeout)
		settings_updated.emit()
	else:
		_request_set_game_length.rpc_id(1, interval, count)

## Oyunu başlatır: herkesi Parti Kurulum ekranına geçirir. Sadece mevcut lobi
## sahibi çağırabilir; en az MIN_PLAYERS_TO_START oyuncu gerekir.
func start_game() -> void:
	if not is_local_owner():
		return
	if players.size() < MIN_PLAYERS_TO_START:
		return
	if is_host:
		_broadcast_game_start()
	else:
		_request_start_game.rpc_id(1)

func _reset_state() -> void:
	multiplayer.multiplayer_peer = null
	players.clear()
	room_code = ""
	is_host = false
	offline_mode = false
	owner_id = 1
	map_seed = ""
	reset_seat_method()
	election_threshold = THRESHOLD_DEFAULT
	election_interval = GameRules.DEFAULT_ELECTION_INTERVAL
	election_count = GameRules.DEFAULT_ELECTION_COUNT
	vote_timeout = 30
	_apply_world_settings(WORLD_DEFAULTS)
	GameRules.configure(election_interval, election_count)
	if not active_mods.is_empty():
		active_mods = []
		PartyPresets.rebuild_icons()
	_has_synced_once = false
	_closing = false
	stage = Stage.LOBBY

# --- Bağlantı olayları -------------------------------------------------

func _on_connected_to_server() -> void:
	_request_join.rpc_id(1, _pending_code, local_player_name, network_signature(), player_uid, ContentPacks.installed_keys())

## Ağ sürüm imzası = oyun sürümü. Godot RPC'leri SIRA NUMARASIYLA eşler; iki
## cihazda farklı sürüm varsa istemcinin istekleri sunucuda yanlış fonksiyona
## gider ya da sessizce düşer. Katılırken karşılaştırılır; her derlemede sürüm
## artırıldığı için farklı derlemeler asla eşleşmez.
## Modlar imzaya girmez (0.0.354): lobi ayarıdır, bkz. active_mods.
func network_signature() -> String:
	return game_version()

## Oyun sürümü (project.godot: application/config/version). Her yeni derlemede
## son rakam 1 artırılır (0.0.1, 0.0.2, ...); Android version/name ile aynı tutulur.
static func game_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))

## Röle peer'ı aynı hatayı room_error ile de bildirebilir; kullanıcıya tek
## mesaj gitsin, ve oda KURARKEN düşen bağlantı "katılma" hatası sanılmasın.
func _on_connection_failed() -> void:
	if _connect_error_reported:
		return
	_connect_error_reported = true
	var hosting := is_host
	multiplayer.multiplayer_peer = null
	if hosting:
		is_host = false
		connection_error.emit("Sunucuya ulaşılamadı.")
	else:
		join_failed.emit("Sunucuya ulaşılamadı.")

func _on_server_disconnected() -> void:
	_reset_state()
	room_closed.emit("Sunucu (oda sahibi) bağlantıyı kapattı.")

func _on_peer_disconnected(id: int) -> void:
	if not is_host or _closing:
		return
	var was_player := players.has(id)
	# OYUN SÜRERKEN DÜŞEN OYUNCU SİLİNMEZ: "ayrıldı" olarak kalır; yerine bot
	# oynar ya da pasif kalır (lobi ayarı). Aynı UID ile dönünce devam eder.
	if was_player and (stage == Stage.IN_GAME or stage == Stage.PARTY_SETUP) and not is_bot(id):
		players[id]["away"] = true
		if id == owner_id:
			owner_id = multiplayer.get_unique_id()
		_sync_player_list.rpc(players, owner_id, election_threshold, election_interval, election_count, vote_timeout)
		_sync_world_settings.rpc(world_settings)
		player_list_updated.emit()
		if stage == Stage.PARTY_SETUP:
			PartyManager.auto_ready_away(id)
			if PartyManager.all_ready():
				finish_party_setup()
		else:
			CardManager.log_event(L.t("%s oyundan düştü: %s.") % [PoliticianPresets.display_name(id),
				L.t("yerine bot oynuyor") if away_mode == AWAY_BOT else L.t("dönene kadar pasif")], id, "", "party_change")
			CardManager._push_state({"type": "player_away", "peer_id": id})
		return
	players.erase(id)
	if id == owner_id:
		# Host olmayan lobi sahibi ayrıldı: oda kapanmaz, sahiplik host'a geçer.
		owner_id = multiplayer.get_unique_id()
	_sync_player_list.rpc(players, owner_id, election_threshold, election_interval, election_count, vote_timeout)
	_sync_world_settings.rpc(world_settings)
	_sync_map_seed.rpc(map_seed)
	_sync_bot_funds_penalty.rpc(bot_funds_penalty)
	player_list_updated.emit()
	if not was_player:
		return
	match stage:
		Stage.PARTY_SETUP:
			# Ayrılan kişi "hazır" bekleniyordu; kalanların hepsi hazırsa başla.
			if PartyManager.all_ready():
				finish_party_setup()
		Stage.IN_GAME:
			CardManager.remove_player(id)

## Sadece host çağırır: tüm istemcileri bilgilendirip sunucuyu kapatır.
func _close_room(reason: String) -> void:
	if _closing:
		return
	_closing = true
	_notify_room_closed.rpc(reason)
	# RPC'nin ağa gitmesi için bir kaç frame bekleyip sonra sunucuyu kapatıyoruz.
	await get_tree().process_frame
	await get_tree().process_frame
	_reset_state()
	room_closed.emit(reason)

## Sadece host çağırır: parti verilerini sıfırlayıp herkesi oyuna başlatır.
func _broadcast_game_start() -> void:
	stage = Stage.PARTY_SETUP
	# HARİTA ŞİMDİ KURULUR: ülke parti kurulumundan önce belli olur. Lobide tohum girildiyse o,
	# yoksa rastgele; herkes aynı tohumla aynı haritayı üretir.
	game_map_seed = int(map_seed) if map_seed != "" else randi_range(1, 999999999)
	GameMap.generate_new(game_map_seed)
	PartyManager.reset()
	for bot in bot_ids():
		PartyManager.add_bot_party(bot)
	_notify_game_start.rpc(game_map_seed)
	game_started.emit()

## Sadece host çağırır (Parti Kurulum ekranındaki geri sayım host'ta bitince):
## herkesi Oyun Ekranı'na geçirir.
func finish_party_setup() -> void:
	# Aşama kontrolü: süre dolması, son "hazır" ve bir oyuncunun ayrılması aynı
	# anda olursa oyun iki kez başlatılmasın.
	if not is_host or stage != Stage.PARTY_SETUP:
		return
	stage = Stage.IN_GAME
	CardManager.init_game()
	_notify_party_setup_finished.rpc()
	party_setup_finished.emit()

@rpc("authority", "reliable")
func _notify_party_setup_finished() -> void:
	if is_host:
		return
	party_setup_finished.emit()

# --- RPC'ler -------------------------------------------------------------

@rpc("any_peer", "reliable")
func _request_join(code: String, player_name: String, signature: String, uid: String = "", mods: Array = []) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if signature != network_signature():
		_join_rejected.rpc_id(sender_id, L.t("Oyun sürümleri farklı (sen %s, oda %s). İki cihazda da aynı güncel sürümü kullanın.") % [
			signature, game_version()])
		multiplayer.multiplayer_peer.disconnect_peer(sender_id)
		return
	if code != room_code:
		_join_rejected.rpc_id(sender_id, L.t("Kod hatalı."))
		multiplayer.multiplayer_peer.disconnect_peer(sender_id)
		return
	if players.size() >= MAX_PLAYERS and (bot_ids().is_empty() or stage != Stage.LOBBY):
		_join_rejected.rpc_id(sender_id, L.t("Oda dolu."))
		multiplayer.multiplayer_peer.disconnect_peer(sender_id)
		return
	if stage != Stage.LOBBY:
		# YENİDEN KATILMA: aynı UID'li, oyundan düşmüş bir oyuncu kaldığı yere döner.
		var old_id := _away_player_with_uid(uid)
		if old_id != -1:
			_rejoin(old_id, sender_id, player_name)
			return
		_join_rejected.rpc_id(sender_id, L.t("Bu odada oyun zaten başladı."))
		multiplayer.multiplayer_peer.disconnect_peer(sender_id)
		return
	# Oda botlarla doluysa en son eklenen bot insan oyuncuya yer açar.
	if players.size() >= MAX_PLAYERS:
		players.erase(bot_ids().back())
	players[sender_id] = {"name": player_name, "uid": uid, "mods": mods}
	# Yeni oyuncuda olmayan modlar kapanır.
	_prune_active_mods()
	_sync_player_list.rpc(players, owner_id, election_threshold, election_interval, election_count, vote_timeout)
	_sync_world_settings.rpc(world_settings)
	_sync_map_seed.rpc(map_seed)
	_sync_bot_funds_penalty.rpc(bot_funds_penalty)
	_sync_active_mods.rpc(active_mods)
	player_list_updated.emit()

func _away_player_with_uid(uid: String) -> int:
	if uid == "":
		return -1
	for peer_id in players.keys():
		if is_away(int(peer_id)) and String(players[peer_id].get("uid", "")) == uid:
			return int(peer_id)
	return -1

## Host: düşmüş oyuncu yeni bağlantısıyla döndü. Eski peer id'ye bağlı bütün
## kayıtlar (sıra, para, el, parti, siyasetçi, puan, oylar) yeni id'ye taşınır;
## istemciye tam durum gönderilir ve oyun ekranına geçer.
func _rejoin(old_id: int, new_id: int, player_name: String) -> void:
	var entry: Dictionary = players[old_id].duplicate()
	entry.erase("away")
	entry["name"] = player_name if player_name != "" else String(entry.get("name", L.t("Oyuncu")))
	players.erase(old_id)
	players[new_id] = entry
	if owner_id == old_id:
		owner_id = new_id
	CardManager.rekey_player(old_id, new_id)
	# Önce istemciye "geri döndün" denir (lobi ekranına gitmesin), sonra her şey.
	_notify_rejoined.rpc_id(new_id, stage, game_map_seed)
	_sync_player_list.rpc(players, owner_id, election_threshold, election_interval, election_count, vote_timeout)
	_sync_world_settings.rpc(world_settings)
	_sync_map_seed.rpc_id(new_id, map_seed)
	_sync_away_mode.rpc_id(new_id, away_mode)
	_sync_bot_funds_penalty.rpc_id(new_id, bot_funds_penalty)
	_sync_seat_method.rpc_id(new_id, seat_method)
	_sync_active_mods.rpc_id(new_id, active_mods)
	PartyManager.broadcast()
	if stage == Stage.IN_GAME:
		CardManager.send_full_state(new_id)
		GovernmentManager._push_state()
		CardManager.log_event(L.t("%s oyuna geri döndü.") % PoliticianPresets.display_name(new_id), new_id, "", "party_change")
		CardManager._push_state({"type": "player_back", "peer_id": new_id})
	player_list_updated.emit()

## İstemci: oyuna geri döndük. Haritayı kur, doğru ekrana geç.
@rpc("authority", "reliable")
func _notify_rejoined(rejoin_stage: int, seed_value: int) -> void:
	_has_synced_once = true
	stage = rejoin_stage
	game_map_seed = seed_value
	GameMap.generate_new(seed_value)
	CardManager._load_province_seat_counts()
	var scene := "res://scenes/GameScreen.tscn" if rejoin_stage == Stage.IN_GAME else "res://scenes/PartySetup.tscn"
	get_tree().change_scene_to_file(scene)

@rpc("authority", "reliable")
func _join_rejected(reason: String) -> void:
	multiplayer.multiplayer_peer = null
	join_failed.emit(reason)

@rpc("authority", "reliable")
func _sync_player_list(new_players: Dictionary, new_owner: int, threshold: float, interval: float, count: int, vote_seconds: int = 30) -> void:
	vote_timeout = vote_seconds
	players = new_players
	owner_id = new_owner
	election_threshold = threshold
	election_interval = interval
	election_count = count
	GameRules.configure(election_interval, election_count)
	if not is_host and not _has_synced_once:
		_has_synced_once = true
		join_succeeded.emit()
	player_list_updated.emit()

## Host-olmayan mevcut sahip, sahipliği devretmek istediğinde host'a istek yollar.
@rpc("any_peer", "reliable")
func _request_transfer_ownership(new_owner_id: int) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != owner_id or not players.has(new_owner_id) or is_bot(new_owner_id):
		return
	owner_id = new_owner_id
	_sync_player_list.rpc(players, owner_id, election_threshold, election_interval, election_count, vote_timeout)
	_sync_world_settings.rpc(world_settings)
	_sync_map_seed.rpc(map_seed)
	_sync_bot_funds_penalty.rpc(bot_funds_penalty)
	player_list_updated.emit()

## Host-olmayan mevcut sahip, baraj değiştirmek istediğinde host'a istek yollar.
@rpc("any_peer", "reliable")
func _request_set_threshold(value: float) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != owner_id:
		return
	election_threshold = snap_threshold(value)
	_sync_settings.rpc(election_threshold, election_interval, election_count, vote_timeout)
	settings_updated.emit()

## Host-olmayan mevcut sahip, oyun süresini değiştirmek istediğinde host'a istek yollar.
@rpc("any_peer", "reliable")
func _request_set_game_length(interval: float, count: int) -> void:
	if not is_host:
		return
	if multiplayer.get_remote_sender_id() != owner_id:
		return
	election_interval = GameRules.snap_interval(interval)
	election_count = clampi(count, GameRules.ELECTION_COUNT_MIN, GameRules.ELECTION_COUNT_MAX)
	GameRules.configure(election_interval, election_count)
	_sync_settings.rpc(election_threshold, election_interval, election_count, vote_timeout)
	settings_updated.emit()

@rpc("authority", "reliable")
func _sync_settings(threshold: float, interval: float, count: int, vote_seconds: int = 30) -> void:
	vote_timeout = vote_seconds
	election_threshold = threshold
	election_interval = interval
	election_count = count
	GameRules.configure(election_interval, election_count)
	settings_updated.emit()

## Harita tohumunu ayarlar (sadece rakam; boş = rastgele). Sadece lobi sahibi.
func set_map_seed(text: String) -> void:
	if not is_local_owner():
		return
	var clean := clean_map_seed(text)
	if is_host:
		map_seed = clean
		if room_code != "":
			_sync_map_seed.rpc(map_seed)
			_sync_bot_funds_penalty.rpc(bot_funds_penalty)
		settings_updated.emit()
	else:
		_request_set_map_seed.rpc_id(1, clean)

static func clean_map_seed(text: String) -> String:
	var digits := ""
	for ch in text.strip_edges():
		if ch >= "0" and ch <= "9":
			digits += ch
	digits = digits.left(MAP_SEED_MAX_DIGITS)
	return "" if digits == "" or int(digits) == 0 else str(int(digits))

@rpc("any_peer", "reliable")
func _request_set_map_seed(text: String) -> void:
	if not is_host or multiplayer.get_remote_sender_id() != owner_id:
		return
	map_seed = clean_map_seed(text)
	_sync_map_seed.rpc(map_seed)
	_sync_bot_funds_penalty.rpc(bot_funds_penalty)
	settings_updated.emit()

@rpc("authority", "reliable")
func _sync_map_seed(value: String) -> void:
	map_seed = value
	settings_updated.emit()

## Host-olmayan mevcut sahip, oyunu başlatmak istediğinde host'a istek yollar.
@rpc("any_peer", "reliable")
func _request_start_game() -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != owner_id:
		return
	if players.size() < MIN_PLAYERS_TO_START:
		return
	_broadcast_game_start()

## Host'tan istemcilere: oyun başlıyor, Parti Kurulum ekranına geç.
@rpc("authority", "reliable")
func _notify_game_start(seed_value: int) -> void:
	if is_host:
		return
	game_map_seed = seed_value
	GameMap.generate_new(seed_value)
	CardManager._load_province_seat_counts()  # vekil sayıları yeni haritadan
	game_started.emit()

## Host'tan istemcilere: oda kapatılıyor, herkes lobiden çıkmalı.
@rpc("authority", "reliable")
func _notify_room_closed(reason: String) -> void:
	if is_host:
		return
	_reset_state()
	room_closed.emit(reason)

func set_vote_timeout(seconds: int) -> void:
	if not is_local_owner() or not VOTE_TIME_OPTIONS.has(seconds):
		return
	if is_host or room_code == "":
		_apply_vote_timeout(seconds)
	else:
		_request_vote_timeout.rpc_id(1, seconds)

func _apply_vote_timeout(seconds: int) -> void:
	if not VOTE_TIME_OPTIONS.has(seconds):
		return
	vote_timeout = seconds
	if room_code != "":
		_sync_settings.rpc(election_threshold, election_interval, election_count, vote_timeout)
	settings_updated.emit()

@rpc("any_peer", "reliable")
func _request_vote_timeout(seconds: int) -> void:
	if is_host and multiplayer.get_remote_sender_id() == owner_id:
		_apply_vote_timeout(seconds)

func set_world_setting(key: String, value: Variant) -> void:
	if not is_local_owner() or not world_option_valid(key, value):
		return
	if not seats_valid(_world_with(key, value)):
		settings_updated.emit()  # kaydırıcı eski değere döner
		return
	if is_host or room_code == "":
		_apply_world_settings(_world_with(key, value))
		if room_code != "":
			_sync_world_settings.rpc(world_settings)
	else:
		_request_world_setting.rpc_id(1, key, value)

## Meclis en az bir vekil: il ve ulusal vekil birlikte sıfır olamaz.
static func seats_valid(values: Dictionary) -> bool:
	return int(values.get("province_seats", 0)) + int(values.get("national_seats", 0)) > 0

## Ayar değişikliği uygulanmış yeni ayarlar.
func _world_with(key: String, value: Variant) -> Dictionary:
	var updated := world_settings.duplicate()
	updated[key] = value
	return updated

func _apply_world_settings(values: Dictionary) -> void:
	for key in WORLD_DEFAULTS:
		var value = values.get(key, WORLD_DEFAULTS[key])
		# Kart pazarı zammı ondalıklıdır: JSON / ağdan tam sayı gelse de eşleşsin.
		if WORLD_DEFAULTS[key] is float and (value is int or value is float):
			value = float(value)
		elif WORLD_DEFAULTS[key] is int and value is float and is_equal_approx(value, roundf(value)):
			value = int(value)
		world_settings[key] = value if world_option_valid(key, value) else WORLD_DEFAULTS[key]
	if not seats_valid(world_settings):
		world_settings["province_seats"] = WORLD_DEFAULTS["province_seats"]
	# Mevcut haritanın il vekilleri yeni toplama göre dağılır (anayasa / lobi).
	var map := get_node_or_null("/root/GameMap")
	if map != null:
		map.reseat(int(world_settings["province_seats"]))
	GameRules.TURN_TIMEOUT = float(world_settings["turn_seconds"])
	GameRules.START_YEAR = int(world_settings["start_year"])
	ElectionModel.NATIONAL_LIST_SEATS = int(world_settings["national_seats"])
	var cards := get_node_or_null("/root/CardManager")
	if cards != null:
		cards._load_province_seat_counts()
	settings_updated.emit()

@rpc("authority", "reliable")
func _sync_world_settings(values: Dictionary) -> void:
	_apply_world_settings(values)

@rpc("any_peer", "reliable")
func _request_world_setting(key: String, value: Variant) -> void:
	if is_host and multiplayer.get_remote_sender_id() == owner_id and world_option_valid(key, value) \
			and seats_valid(_world_with(key, value)):
		_apply_world_settings(_world_with(key, value))
		_sync_world_settings.rpc(world_settings)
