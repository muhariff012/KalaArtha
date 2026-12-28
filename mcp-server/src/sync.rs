//! Server pendamping sinkronisasi real-time KalaArtha.
//!
//! Pengguna men-deploy server ini sendiri (satu binary Rust, tanpa
//! database server eksternal), lalu menyalin URL + token ke
//! Pengaturan -> Integrasi Real-Time di aplikasi.
//!
//! Kontrak API:
//! - `GET /health` -> `{ok, service, version}`
//! - `GET /v1/events/{eventId}/state` -> `{revision, updatedAt, state}`
//!   atau 404 bila acara belum ada.
//! - `PUT /v1/events/{eventId}/state`
//!   `{baseRevision, state, clientId}` -> `{revision, updatedAt}`,
//!   atau 409 `{revision, state}` bila baseRevision kedaluwarsa.
//!
//! Autentikasi: `Authorization: Bearer <KALAARTHA_SYNC_TOKEN>`.
//! Token sinkronisasi berbeda dari token MCP dan hanya untuk
//! perangkat manusia; AI/MCP tidak mempunyai akses ke endpoint ini.
//! Payload yang memuat password/hash keuangan ditolak keras.
//!
//! Penyimpanan: satu berkas JSON per acara di folder data, ditulis
//! atomik (tmp + rename). Ini database lokal milik server pendamping;
//! tidak memerlukan SQLite/Postgres terpisah.

use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use std::fs;
use std::io::{Read, Write};
use std::collections::HashMap;
use std::net::{TcpListener, TcpStream};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

pub struct SyncServer {
    pub data_dir: PathBuf,
    token_hash: [u8; 32],
    /// Rate limit sederhana per IP: (jendela unix menit, jumlah).
    rate: Mutex<HashMap<String, (u64, u32)>>,
}

fn hash_token(token: &str) -> [u8; 32] {
    let mut hasher = Sha256::new();
    hasher.update(token.as_bytes());
    hasher.finalize().into()
}

fn now_unix() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

/// Buat token acak untuk ditempel ke Pengaturan aplikasi.
pub fn generate_token() -> String {
    use rand_core::{OsRng, RngCore};
    let mut bytes = [0u8; 24];
    OsRng.fill_bytes(&mut bytes);
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

impl SyncServer {
    pub fn new(data_dir: PathBuf, token: &str) -> Result<Self, String> {
        if token.trim().len() < 16 {
            return Err(
                "KALAARTHA_SYNC_TOKEN wajib diisi minimal 16 karakter. \
                 Buat dengan: kalaartha-mcp gen-sync-token"
                    .to_string(),
            );
        }
        Ok(Self {
            data_dir,
            token_hash: hash_token(token.trim()),
            rate: Mutex::new(HashMap::new()),
        })
    }

    pub fn from_env() -> Result<Self, String> {
        let token = std::env::var("KALAARTHA_SYNC_TOKEN").map_err(|_| {
            "KALAARTHA_SYNC_TOKEN belum diisi. Buat token dengan \
             `kalaartha-mcp gen-sync-token`, lalu jalankan server \
             dengan token itu."
                .to_string()
        })?;
        let data_dir = std::env::var("KALAARTHA_SYNC_DATA_DIR")
            .map(PathBuf::from)
            .unwrap_or_else(|_| {
                let home = std::env::var("HOME").unwrap_or_else(|_| ".".to_string());
                Path::new(&home).join(".local/share/kalaartha-sync")
            });
        Self::new(data_dir, &token)
    }

    fn authorized(&self, headers: &str) -> bool {
        for line in headers.lines() {
            let lower = line.to_lowercase();
            if let Some(value) = lower.strip_prefix("authorization:") {
                let value = value.trim();
                if let Some(token) = value.strip_prefix("bearer ") {
                    // Bandingkan hash secara constant-time, bukan
                    // token mentah.
                    let candidate = hash_token(token.trim());
                    let mut diff = 0u8;
                    for i in 0..32 {
                        diff |= candidate[i] ^ self.token_hash[i];
                    }
                    return diff == 0;
                }
            }
        }
        false
    }

    fn event_path(&self, event_id: &str) -> Option<PathBuf> {
        if event_id.is_empty()
            || !event_id
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_')
        {
            return None;
        }
        Some(self.data_dir.join(format!("event-{event_id}.json")))
    }

    fn read_event(&self, event_id: &str) -> Option<Value> {
        let path = self.event_path(event_id)?;
        let text = fs::read_to_string(path).ok()?;
        serde_json::from_str(&text).ok()
    }

    fn audit(&self, action: &str, detail: &str) {
        let _ = fs::create_dir_all(&self.data_dir);
        let line = json!({
            "at": now_unix(),
            "action": action,
            "detail": detail,
        })
        .to_string();
        if let Ok(mut file) = fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(self.data_dir.join("sync-audit.jsonl"))
        {
            let _ = writeln!(file, "{line}");
        }
    }

    /// Tangani satu permintaan HTTP; mengembalikan (status, body JSON).
    pub fn handle(&self, method: &str, path: &str, headers: &str, body: &str) -> (u16, Value) {
        if !self.authorized(headers) {
            self.audit("sync_ditolak", "token tidak valid");
            return (401, json!({"error": "token tidak valid"}));
        }
        if method == "GET" && path == "/health" {
            return (
                200,
                json!({
                    "ok": true,
                    "service": "kalaartha-sync",
                    "version": env!("CARGO_PKG_VERSION"),
                }),
            );
        }
        let parts: Vec<&str> = path.trim_matches('/').split('/').collect();
        if parts.len() == 4 && parts[0] == "v1" && parts[1] == "events" && parts[3] == "state" {
            let event_id = parts[2];
            return match method {
                "GET" => match self.read_event(event_id) {
                    Some(record) => (200, record),
                    None => (404, json!({"error": "acara belum ada di server"})),
                },
                "PUT" => self.put_event(event_id, body),
                _ => (405, json!({"error": "metode tidak didukung"})),
            };
        }
        (404, json!({"error": "endpoint tidak dikenal"}))
    }

    fn put_event(&self, event_id: &str, body: &str) -> (u16, Value) {
        let Some(path) = self.event_path(event_id) else {
            return (400, json!({"error": "eventId tidak valid"}));
        };
        let payload: Value = match serde_json::from_str(body) {
            Ok(value) => value,
            Err(_) => return (400, json!({"error": "body harus JSON"})),
        };
        let Some(state) = payload.get("state").filter(|s| s.is_object()) else {
            return (400, json!({"error": "state harus objek JSON"}));
        };
        if contains_finance_secret(state) {
            self.audit(
                "sync_ditolak_password_keuangan",
                "payload memuat password/hash keuangan",
            );
            return (
                400,
                json!({"error": "payload memuat password/hash keuangan; ditolak"}),
            );
        }
        let base_revision = payload
            .get("baseRevision")
            .and_then(Value::as_u64)
            .unwrap_or(0);
        let current = self.read_event(event_id);
        let current_revision = current
            .as_ref()
            .and_then(|r| r.get("revision"))
            .and_then(Value::as_u64)
            .unwrap_or(0);
        if base_revision != current_revision {
            return (
                409,
                current.unwrap_or_else(|| json!({"revision": 0, "state": {}})),
            );
        }
        let revision = current_revision + 1;
        let record = json!({
            "revision": revision,
            "updatedAt": now_unix(),
            "state": state,
        });
        if let Err(error) = fs::create_dir_all(&self.data_dir) {
            return (500, json!({"error": format!("folder data: {error}")}));
        }
        let temporary = self.data_dir.join(format!("event-{event_id}.json.tmp"));
        let text = record.to_string();
        if fs::write(&temporary, text).is_err()
            || fs::rename(&temporary, &path).is_err()
        {
            return (500, json!({"error": "gagal menyimpan data acara"}));
        }
        let client = payload
            .get("clientId")
            .and_then(Value::as_str)
            .unwrap_or("perangkat");
        self.audit(
            "sync_put",
            &format!("acara {event_id} revisi {revision} dari {client}"),
        );
        (200, json!({"revision": revision, "updatedAt": now_unix()}))
    }

    pub fn serve(self: Arc<Self>, port: u16) -> Result<(), String> {
        let listener = TcpListener::bind(("0.0.0.0", port))
            .map_err(|error| format!("Port {port} tidak dapat dibuka: {error}"))?;
        println!(
            "KalaArtha sync server berjalan di http://0.0.0.0:{port} \
             (data: {}). Salin URL + token ke Pengaturan aplikasi.",
            self.data_dir.display()
        );
        let active = Arc::new(AtomicUsize::new(0));
        for stream in listener.incoming() {
            match stream {
                Ok(stream) => {
                    let ip = stream
                        .peer_addr()
                        .map(|addr| addr.ip().to_string())
                        .unwrap_or_default();
                    if !self.allow_request(&ip) {
                        self.audit("sync_rate_limit", &ip);
                        let mut stream = stream;
                        let _ = write!(
                            stream,
                            "HTTP/1.1 429 Too Many Requests\r\n\
                             Content-Type: application/json\r\n\
                             Content-Length: 32\r\nConnection: close\r\n\r\n\
                             {{\"error\":\"terlalu banyak permintaan\"}}"
                        );
                        continue;
                    }
                    // Satu thread per koneksi (maks. 64) agar koneksi
                    // lambat tidak memblokir perangkat lain.
                    if active.fetch_add(1, Ordering::SeqCst) >= 64 {
                        active.fetch_sub(1, Ordering::SeqCst);
                        continue;
                    }
                    let server = Arc::clone(&self);
                    let active = Arc::clone(&active);
                    std::thread::spawn(move || {
                        let _ = server.handle_stream(stream);
                        active.fetch_sub(1, Ordering::SeqCst);
                    });
                }
                Err(error) => eprintln!("Koneksi gagal: {error}"),
            }
        }
        Ok(())
    }

    /// Maksimal 240 permintaan per menit per IP.
    fn allow_request(&self, ip: &str) -> bool {
        let minute = now_unix() / 60;
        let mut rate = self.rate.lock().unwrap();
        rate.retain(|_, value| value.0 == minute);
        let entry = rate.entry(ip.to_string()).or_insert((minute, 0));
        if entry.0 != minute {
            *entry = (minute, 0);
        }
        entry.1 += 1;
        entry.1 <= 240
    }

    fn handle_stream(&self, mut stream: TcpStream) -> std::io::Result<()> {
        // Anti slowloris: koneksi menggantung diputus 10 detik.
        let _ = stream.set_read_timeout(Some(Duration::from_secs(10)));
        let _ = stream.set_write_timeout(Some(Duration::from_secs(10)));
        let mut buffer = Vec::new();
        let mut chunk = [0u8; 8192];
        let mut header_end = None;
        let mut content_length = 0usize;
        loop {
            let read = stream.read(&mut chunk)?;
            if read == 0 {
                break;
            }
            buffer.extend_from_slice(&chunk[..read]);
            if header_end.is_none() {
                if let Some(pos) = find_subslice(&buffer, b"\r\n\r\n") {
                    header_end = Some(pos + 4);
                    let head = String::from_utf8_lossy(&buffer[..pos]).to_lowercase();
                    for line in head.lines() {
                        if let Some(value) = line.strip_prefix("content-length:") {
                            content_length = value.trim().parse().unwrap_or(0);
                        }
                    }
                }
            }
            if let Some(end) = header_end {
                if buffer.len() >= end + content_length {
                    break;
                }
            }
            if buffer.len() > 16 * 1024 * 1024 {
                let payload = "{\"error\":\"body terlalu besar\"}";
                write!(
                    stream,
                    "HTTP/1.1 413 Payload Too Large\r\n\
                     Content-Type: application/json\r\n\
                     Content-Length: {}\r\nConnection: close\r\n\r\n{payload}",
                    payload.len()
                )?;
                return stream.flush();
            }
        }
        let text = String::from_utf8_lossy(&buffer).to_string();
        let (head, body) = match text.split_once("\r\n\r\n") {
            Some((head, body)) => (head.to_string(), body.to_string()),
            None => (text.clone(), String::new()),
        };
        let mut first = head.lines().next().unwrap_or("").split_whitespace();
        let method = first.next().unwrap_or("GET");
        let path = first.next().unwrap_or("/");
        let path = path.split('?').next().unwrap_or("/");
        let (status, response) = self.handle(method, path, &head, &body);
        let reason = match status {
            200 => "OK",
            400 => "Bad Request",
            401 => "Unauthorized",
            404 => "Not Found",
            405 => "Method Not Allowed",
            409 => "Conflict",
            _ => "Internal Server Error",
        };
        let payload = response.to_string();
        write!(
            stream,
            "HTTP/1.1 {status} {reason}\r\nContent-Type: application/json\r\n\
             Content-Length: {}\r\nConnection: close\r\n\r\n{payload}",
            payload.len()
        )?;
        stream.flush()
    }
}

fn find_subslice(haystack: &[u8], needle: &[u8]) -> Option<usize> {
    haystack
        .windows(needle.len())
        .position(|window| window == needle)
}

/// Password/hash keuangan tidak pernah boleh masuk server sinkron.
fn contains_finance_secret(value: &Value) -> bool {
    match value {
        Value::Object(map) => map.iter().any(|(key, item)| {
            let key = key.to_lowercase();
            key.contains("financepassword")
                || key.contains("password_keuangan")
                || key == "finance_password_hash"
                || contains_finance_secret(item)
        }),
        Value::Array(items) => items.iter().any(contains_finance_secret),
        _ => false,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn server() -> SyncServer {
        let dir = std::env::temp_dir().join(format!(
            "kalaartha-sync-test-{}-{}",
            std::process::id(),
            now_unix()
        ));
        SyncServer::new(dir, "token-uji-yang-cukup-panjang").unwrap()
    }

    const AUTH: &str = "authorization: Bearer token-uji-yang-cukup-panjang";

    #[test]
    fn health_dan_auth() {
        let server = server();
        let (status, body) = server.handle("GET", "/health", AUTH, "");
        assert_eq!(status, 200);
        assert_eq!(body["service"], "kalaartha-sync");
        let (status, _) = server.handle("GET", "/health", "", "");
        assert_eq!(status, 401);
        let (status, _) = server.handle(
            "GET",
            "/health",
            "authorization: Bearer token-salah-yang-panjang",
            "",
        );
        assert_eq!(status, 401);
    }

    #[test]
    fn put_get_dan_konflik_revisi() {
        let server = server();
        let (status, _) = server.handle("GET", "/v1/events/acara-1/state", AUTH, "");
        assert_eq!(status, 404);
        let body = json!({
            "baseRevision": 0,
            "state": {"tasks": [{"id": "t1", "title": "Dari perangkat A"}]},
            "clientId": "A",
        })
        .to_string();
        let (status, response) =
            server.handle("PUT", "/v1/events/acara-1/state", AUTH, &body);
        assert_eq!(status, 200);
        assert_eq!(response["revision"], 1);
        let (status, response) =
            server.handle("GET", "/v1/events/acara-1/state", AUTH, "");
        assert_eq!(status, 200);
        assert_eq!(response["state"]["tasks"][0]["title"], "Dari perangkat A");
        // baseRevision basi -> 409 berisi keadaan server.
        let (status, response) =
            server.handle("PUT", "/v1/events/acara-1/state", AUTH, &body);
        assert_eq!(status, 409);
        assert_eq!(response["revision"], 1);
    }

    #[test]
    fn payload_password_keuangan_ditolak() {
        let server = server();
        let body = json!({
            "baseRevision": 0,
            "state": {"committee": {"financePasswordHash": "rahasia"}},
        })
        .to_string();
        let (status, _) = server.handle("PUT", "/v1/events/acara-2/state", AUTH, &body);
        assert_eq!(status, 400);
    }
}
