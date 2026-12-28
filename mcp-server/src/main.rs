use kalaartha_mcp::model::{Caller, FinanceSession, ProposalStatus, Role};
use kalaartha_mcp::security::{
    caller_from_env, hash_password, require_finance_unlocked, validate_password_strength,
    verify_password,
};
use kalaartha_mcp::store::{now_unix, Store};
use kalaartha_mcp::tools::{call_tool, decide_proposal, tool_definitions};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::io::{self, BufRead, Write};

fn main() {
    if let Err(error) = run() {
        eprintln!("KalaArtha MCP: {error}");
        std::process::exit(1);
    }
}

fn run() -> Result<(), String> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let store = Store::from_env();
    match args.first().map(String::as_str) {
        None | Some("serve") => serve(&store),
        Some("setup-password") => setup_password(&store),
        Some("change-password") => change_password(&store),
        Some("reset-password") => reset_password(&store),
        Some("unlock") => unlock(&store, &args),
        Some("lock") => {
            store.clear_session();
            println!("Sesi keuangan dikunci.");
            Ok(())
        }
        Some("status") => status(&store),
        Some("proposals") => proposals(&store),
        Some("approve") => decide_cli(&store, &args, true),
        Some("reject") => decide_cli(&store, &args, false),
        Some("sync-serve") => sync_serve(&args),
        Some("gen-sync-token") => {
            println!("{}", kalaartha_mcp::sync::generate_token());
            Ok(())
        }
        Some("appoint-treasurer") => appoint_treasurer(&store, &args),
        Some("set-finance-editor") => set_finance_editor(&store, &args),
        Some("help") | Some("--help") | Some("-h") => {
            print_help();
            Ok(())
        }
        Some(other) => Err(format!(
            "Perintah tidak dikenal: {other}. Jalankan dengan --help."
        )),
    }
}

fn print_help() {
    println!(
        "KalaArtha MCP Server\n\n\
         Pemakaian:\n\
         \x20 kalaartha-mcp serve\n\
         \x20 kalaartha-mcp sync-serve [--port 8787]  (butuh KALAARTHA_SYNC_TOKEN)\n\
         \x20 kalaartha-mcp gen-sync-token\n\
         \x20 kalaartha-mcp setup-password\n\
         \x20 kalaartha-mcp change-password\n\
         \x20 kalaartha-mcp reset-password\n\
         \x20 kalaartha-mcp unlock --user-id ID_KETUA_ATAU_KOORDINATOR_ATAU_EDITOR\n\
         \x20 kalaartha-mcp lock\n\
         \x20 kalaartha-mcp status\n\
         \x20 kalaartha-mcp proposals\n\
         \x20 kalaartha-mcp approve --proposal ID_USULAN --approver ID_KETUA_ATAU_KOORDINATOR\n\
         \x20 kalaartha-mcp reject --proposal ID_USULAN --approver ID_KETUA_ATAU_KOORDINATOR\n\
         \x20 kalaartha-mcp appoint-treasurer --ketua-id ID --member-id ID\n\
         \x20 kalaartha-mcp set-finance-editor --bendahara-id ID --member-id ID --enabled true\n\n\
         Password hanya dimasukkan manusia lewat terminal ini. AI tidak \
         mempunyai tool password."
    );
}

fn serve(store: &Store) -> Result<(), String> {
    let caller = caller_from_env()?;
    let stdin = io::stdin();
    let stdout = io::stdout();
    let mut writer = stdout.lock();
    for line in stdin.lock().lines() {
        let line = line.map_err(|error| format!("Input MCP gagal dibaca: {error}"))?;
        if line.trim().is_empty() {
            continue;
        }
        let request: Value = match serde_json::from_str(&line) {
            Ok(value) => value,
            Err(error) => {
                write_response(
                    &mut writer,
                    json!({
                        "jsonrpc":"2.0",
                        "id":null,
                        "error":{"code":-32700,"message":format!("JSON tidak valid: {error}")}
                    }),
                )?;
                continue;
            }
        };
        if let Some(response) = handle_request(store, &caller, &request) {
            write_response(&mut writer, response)?;
        }
    }
    Ok(())
}

fn write_response(writer: &mut impl Write, response: Value) -> Result<(), String> {
    writeln!(writer, "{response}")
        .and_then(|_| writer.flush())
        .map_err(|error| format!("Output MCP gagal ditulis: {error}"))
}

fn handle_request(store: &Store, caller: &Caller, request: &Value) -> Option<Value> {
    let method = request.get("method").and_then(Value::as_str).unwrap_or("");
    let id = request.get("id").cloned();
    if id.is_none() {
        // Notifikasi, termasuk notifications/initialized, tidak dibalas.
        return None;
    }
    let id = id.unwrap();
    let params = request.get("params").cloned().unwrap_or_else(|| json!({}));
    let result = match method {
        "initialize" => Ok(json!({
            "protocolVersion": params
                .get("protocolVersion")
                .and_then(Value::as_str)
                .unwrap_or("2025-03-26"),
            "capabilities": {"tools": {"listChanged": false}},
            "serverInfo": {"name":"kalaartha-mcp","version":"1.1.0"},
            "instructions": "AI DILARANG mengakses keuangan: tidak ada tool keuangan. AI hanya mengusulkan jadwal, tugas, pembagian tim, dan struktur sebagai draft menunggu persetujuan Ketua/Koordinator. Keuangan murni diatur manusia Bendahara dengan password dari Ketua."
        })),
        "ping" => Ok(json!({})),
        "tools/list" => Ok(json!({"tools": tool_definitions()})),
        "tools/call" => {
            let name = params.get("name").and_then(Value::as_str).unwrap_or("");
            let arguments = params
                .get("arguments")
                .cloned()
                .unwrap_or_else(|| json!({}));
            match call_tool(store, caller, name, &arguments) {
                Ok(value) => Ok(json!({
                    "content":[{"type":"text","text":serde_json::to_string_pretty(&value).unwrap_or_default()}],
                    "structuredContent":value,
                    "isError":false
                })),
                Err(error) => Ok(json!({
                    "content":[{"type":"text","text":error}],
                    "isError":true
                })),
            }
        }
        _ => Err((-32601, format!("Method tidak dikenal: {method}"))),
    };
    Some(match result {
        Ok(value) => json!({"jsonrpc":"2.0","id":id,"result":value}),
        Err((code, message)) => json!({
            "jsonrpc":"2.0",
            "id":id,
            "error":{"code":code,"message":message}
        }),
    })
}

fn prompt_password(label: &str) -> Result<String, String> {
    rpassword::prompt_password(label)
        .map_err(|error| format!("Password tidak dapat dibaca: {error}"))
}

fn require_chair(
    data: &kalaartha_mcp::model::StoreData,
) -> Result<String, String> {
    let chair = data
        .members
        .iter()
        .find(|member| member.role == Role::Ketua)
        .ok_or_else(|| "Ketua belum ada. Buat struktur panitia dulu.".to_string())?;
    Ok(chair.name.clone())
}

const FINANCE_PASSWORD_ALERT: &str = "PERHATIAN: Password ini digunakan untuk tim keuangan (Bendahara). Berikan password ini hanya kepada Bendahara/tim keuangan, jangan dibagikan ke anggota lain.";

fn setup_password(store: &Store) -> Result<(), String> {
    let mut data = store.load()?;
    if data.finance_password_hash.is_some() {
        return Err("Password keuangan sudah dibuat. Gunakan change-password.".to_string());
    }
    let chair = require_chair(&data)?;
    println!("Ketua membuat password keuangan untuk grup {}.", data.committee_name);
    println!("{FINANCE_PASSWORD_ALERT}");
    println!("Password minimal 8 karakter dan memuat huruf + angka.");
    let first = prompt_password(&format!("{chair} (Ketua), buat password keuangan: "))?;
    let confirmation =
        prompt_password(&format!("{chair} (Ketua), ulangi password: "))?;
    if first != confirmation {
        return Err("Konfirmasi Ketua tidak sama.".to_string());
    }
    validate_password_strength(&first)?;
    data.finance_password_hash = Some(hash_password(&first)?);
    store.save(&data)?;
    store.audit("ketua", "Ketua", "setup_password", "berhasil", "Argon2id");
    println!("Password keuangan tersimpan sebagai hash Argon2id. Password asli tidak disimpan.");
    println!("{FINANCE_PASSWORD_ALERT}");
    Ok(())
}

fn change_password(store: &Store) -> Result<(), String> {
    let mut data = store.load()?;
    let existing = data
        .finance_password_hash
        .clone()
        .ok_or_else(|| "Password keuangan belum dibuat.".to_string())?;
    let chair = require_chair(&data)?;
    let old = prompt_password("Password keuangan lama: ")?;
    if !verify_password(&old, &existing) {
        store.audit("ketua", "Ketua", "change_password", "ditolak", "password lama salah");
        return Err("Password lama salah.".to_string());
    }
    let first = prompt_password(&format!("{chair} (Ketua), password baru: "))?;
    let confirmation = prompt_password(&format!("{chair} (Ketua), ulangi password baru: "))?;
    if first != confirmation {
        return Err("Konfirmasi Ketua tidak sama.".to_string());
    }
    validate_password_strength(&first)?;
    data.finance_password_hash = Some(hash_password(&first)?);
    store.save(&data)?;
    store.clear_session();
    store.audit("ketua", "Ketua", "change_password", "berhasil", "sesi ditutup");
    println!("Password keuangan diganti dan sesi lama dikunci.");
    println!("{FINANCE_PASSWORD_ALERT}");
    Ok(())
}

fn prompt_line(label: &str) -> Result<String, String> {
    print!("{label}");
    io::stdout().flush().map_err(|error| error.to_string())?;
    let mut line = String::new();
    io::stdin()
        .read_line(&mut line)
        .map_err(|error| error.to_string())?;
    Ok(line.trim().to_string())
}

fn reset_password(store: &Store) -> Result<(), String> {
    let mut data = store.load()?;
    let chair = require_chair(&data)?;
    println!("Reset dilakukan Ketua dengan konfirmasi SETUJU.");
    println!("{FINANCE_PASSWORD_ALERT}");
    if prompt_line(&format!("{chair} (Ketua), ketik SETUJU: "))? != "SETUJU" {
        return Err("Konfirmasi Ketua tidak diberikan.".to_string());
    }
    let first = prompt_password(&format!("{chair} (Ketua), password baru: "))?;
    let confirmation = prompt_password(&format!("{chair} (Ketua), ulangi password baru: "))?;
    if first != confirmation {
        return Err("Konfirmasi Ketua tidak sama.".to_string());
    }
    validate_password_strength(&first)?;
    data.finance_password_hash = Some(hash_password(&first)?);
    store.save(&data)?;
    store.clear_session();
    store.audit("ketua", "Ketua", "reset_password", "berhasil", "konfirmasi Ketua");
    println!("Password keuangan direset Ketua dan sesi lama dikunci.");
    println!("{FINANCE_PASSWORD_ALERT}");
    Ok(())
}

#[derive(Debug, Default, Serialize, Deserialize)]
struct UnlockState {
    failed_attempts: u32,
    lockout_count: u32,
    locked_until_unix: i64,
}

fn unlock_state_path(store: &Store) -> std::path::PathBuf {
    store.data_dir.join("finance-unlock-state.json")
}

fn load_unlock_state(store: &Store) -> UnlockState {
    std::fs::read_to_string(unlock_state_path(store))
        .ok()
        .and_then(|text| serde_json::from_str(&text).ok())
        .unwrap_or_default()
}

fn save_unlock_state(store: &Store, state: &UnlockState) {
    if std::fs::create_dir_all(&store.data_dir).is_ok() {
        if let Ok(text) = serde_json::to_string_pretty(state) {
            let _ = std::fs::write(unlock_state_path(store), text);
        }
    }
}

fn option_value(args: &[String], name: &str) -> Option<String> {
    args.windows(2)
        .find(|pair| pair[0] == name)
        .map(|pair| pair[1].clone())
}

fn unlock(store: &Store, args: &[String]) -> Result<(), String> {
    let user_id = option_value(args, "--user-id")
        .ok_or_else(|| "Gunakan unlock --user-id ID_ANGGOTA.".to_string())?;
    let data = store.load()?;
    let member = data
        .member(&user_id)
        .ok_or_else(|| "Anggota tidak ditemukan.".to_string())?
        .clone();
    if !member.has_finance_permission() {
        store.audit(&user_id, member.role.label(), "unlock", "ditolak", "bukan Bendahara/editor");
        return Err(
            "Hanya Bendahara atau editor pilihan Bendahara yang dapat membuka keuangan."
                .to_string(),
        );
    }
    let hash = data
        .finance_password_hash
        .clone()
        .ok_or_else(|| "Password keuangan belum dibuat Ketua.".to_string())?;
    let mut state = load_unlock_state(store);
    if state.locked_until_unix > now_unix() {
        return Err(format!(
            "Terlalu banyak password salah. Coba lagi dalam {} detik.",
            state.locked_until_unix - now_unix()
        ));
    }
    let password = prompt_password(&format!(
        "Password keuangan untuk {} ({}): ",
        member.name,
        member.role.label()
    ))?;
    if !verify_password(&password, &hash) {
        state.failed_attempts += 1;
        let detail = format!("percobaan salah ke-{}", state.failed_attempts);
        if state.failed_attempts >= 5 {
            state.lockout_count += 1;
            let minutes = match state.lockout_count {
                1 => 1,
                2 => 5,
                _ => 15,
            };
            state.locked_until_unix = now_unix() + minutes * 60;
            state.failed_attempts = 0;
            save_unlock_state(store, &state);
            store.audit(&user_id, member.role.label(), "unlock", "terkunci_sementara", &detail);
            return Err(format!(
                "Password salah 5 kali. Buka kunci ditunda {minutes} menit."
            ));
        }
        save_unlock_state(store, &state);
        store.audit(&user_id, member.role.label(), "unlock", "ditolak", &detail);
        return Err("Password keuangan salah.".to_string());
    }
    state.failed_attempts = 0;
    state.locked_until_unix = 0;
    save_unlock_state(store, &state);
    store.save_session(&FinanceSession {
        user_id: member.id.clone(),
        expires_at_unix: now_unix() + 10 * 60,
    })?;
    store.audit(&member.id, member.role.label(), "unlock", "berhasil", "sesi 10 menit");
    println!(
        "Keuangan terbuka untuk {} selama 10 menit. Gunakan perintah lock untuk mengunci sekarang.",
        member.name
    );
    Ok(())
}

fn status(store: &Store) -> Result<(), String> {
    let data = store.load()?;
    let session = store.load_session();
    let active = session
        .as_ref()
        .map(|session| session.expires_at_unix > now_unix())
        .unwrap_or(false);
    println!(
        "{}",
        serde_json::to_string_pretty(&json!({
            "grup": data.committee_name,
            "anggota": data.members.len(),
            "bendahara": data.treasurer().map(|m| json!({"id":m.id,"nama":m.name})),
            "editor_keuangan": data.members.iter().filter(|m| m.finance_editor)
                .map(|m| json!({"id":m.id,"nama":m.name})).collect::<Vec<_>>(),
            "password_keuangan_sudah_dibuat": data.finance_password_hash.is_some(),
            "sesi_keuangan_terbuka": active,
            "sesi_untuk": if active { session.map(|s| s.user_id) } else { None },
            "usulan_menunggu": data.proposals.iter()
                .filter(|p| p.status == ProposalStatus::MenungguPersetujuan).count(),
            "folder_data": store.data_dir
        }))
        .unwrap_or_default()
    );
    Ok(())
}

fn proposals(store: &Store) -> Result<(), String> {
    let data = store.load()?;
    let pending: Vec<Value> = data
        .proposals
        .iter()
        .filter(|proposal| proposal.status == ProposalStatus::MenungguPersetujuan)
        .map(|proposal| {
            json!({
                "id":proposal.id,
                "jenis":proposal.kind,
                "judul":proposal.title,
                "diminta_oleh":proposal.requested_by,
                "payload":proposal.payload
            })
        })
        .collect();
    println!(
        "{}",
        serde_json::to_string_pretty(&pending).unwrap_or_default()
    );
    Ok(())
}

fn decide_cli(store: &Store, args: &[String], approve: bool) -> Result<(), String> {
    let proposal = option_value(args, "--proposal")
        .ok_or_else(|| "Gunakan --proposal ID_USULAN.".to_string())?;
    let approver = option_value(args, "--approver")
        .ok_or_else(|| "Gunakan --approver ID_PENYETUJU.".to_string())?;
    let result = decide_proposal(store, &proposal, &approver, approve)?;
    println!(
        "{}",
        serde_json::to_string_pretty(&result).unwrap_or_default()
    );
    Ok(())
}

fn appoint_treasurer(store: &Store, args: &[String]) -> Result<(), String> {
    let chair_id = option_value(args, "--ketua-id")
        .ok_or_else(|| "Gunakan --ketua-id ID.".to_string())?;
    let member_id = option_value(args, "--member-id")
        .ok_or_else(|| "Gunakan --member-id ID.".to_string())?;
    let mut data = store.load()?;
    let chair = data
        .member(&chair_id)
        .ok_or_else(|| "Ketua tidak ditemukan.".to_string())?;
    if chair.role != Role::Ketua {
        return Err("Hanya Ketua yang menunjuk Bendahara.".to_string());
    }
    if data.member(&member_id).is_none() {
        return Err("Calon Bendahara bukan anggota grup.".to_string());
    }
    for member in &mut data.members {
        if member.role == Role::Bendahara && member.id != member_id {
            member.role = Role::Anggota;
        }
        member.finance_editor = false;
        if member.id == member_id {
            member.role = Role::Bendahara;
        }
    }
    let member_roles: std::collections::HashMap<String, Role> = data
        .members
        .iter()
        .map(|member| (member.id.clone(), member.role.clone()))
        .collect();
    for position in &mut data.positions {
        if let Some(id) = &position.member_id {
            if let Some(role) = member_roles.get(id) {
                position.role = role.clone();
                if *role == Role::Bendahara {
                    position.title = "Bendahara".to_string();
                }
            }
        }
    }
    store.save(&data)?;
    store.clear_session();
    store.audit(&chair_id, "Ketua", "appoint_treasurer", "berhasil", &member_id);
    println!("Bendahara baru ditunjuk. Daftar editor dikosongkan agar Bendahara memilih sendiri.");
    Ok(())
}

fn set_finance_editor(store: &Store, args: &[String]) -> Result<(), String> {
    let treasurer_id = option_value(args, "--bendahara-id")
        .ok_or_else(|| "Gunakan --bendahara-id ID.".to_string())?;
    let member_id = option_value(args, "--member-id")
        .ok_or_else(|| "Gunakan --member-id ID.".to_string())?;
    let enabled = match option_value(args, "--enabled").as_deref() {
        Some("true") => true,
        Some("false") => false,
        _ => return Err("Gunakan --enabled true atau false.".to_string()),
    };
    let mut data = store.load()?;
    let treasurer = data
        .member(&treasurer_id)
        .cloned()
        .ok_or_else(|| "Bendahara tidak ditemukan.".to_string())?;
    if treasurer.role != Role::Bendahara {
        return Err("Hanya Bendahara yang memilih editor keuangan.".to_string());
    }
    require_finance_unlocked(
        store,
        &data,
        &Caller {
            id: treasurer.id.clone(),
            name: treasurer.name.clone(),
            role: treasurer.role.clone(),
        },
    )?;
    let member = data
        .member_mut(&member_id)
        .ok_or_else(|| "Anggota tidak ditemukan.".to_string())?;
    if member.role == Role::Bendahara {
        return Err("Bendahara sudah pemilik utama keuangan.".to_string());
    }
    member.finance_editor = enabled;
    let member_name = member.name.clone();
    store.save(&data)?;
    store.audit(
        &treasurer_id,
        "Bendahara",
        "set_finance_editor",
        "berhasil",
        &format!("{member_id}={enabled}"),
    );
    println!(
        "{} {} editor keuangan pilihan Bendahara.",
        member_name,
        if enabled { "menjadi" } else { "tidak lagi menjadi" }
    );
    Ok(())
}


fn sync_serve(args: &[String]) -> Result<(), String> {
    let mut port: u16 = 8787;
    let mut index = 0;
    while index < args.len() {
        if args[index] == "--port" {
            port = args
                .get(index + 1)
                .and_then(|value| value.parse().ok())
                .ok_or("--port membutuhkan nomor port yang valid")?;
            index += 1;
        }
        index += 1;
    }
    std::sync::Arc::new(kalaartha_mcp::sync::SyncServer::from_env()?).serve(port)
}
