use crate::model::{
    Caller, Member, Position, Proposal, ProposalStatus, Role, Schedule, StoreData, Task,
};
use crate::store::{now_unix, Store};
use serde_json::{json, Value};
use std::collections::HashMap;

pub fn tool_definitions() -> Value {
    json!([
        tool("buat_jadwal", "Usulkan jadwal panitia (draft Usulan AI). Hanya Ketua/Koordinator; resmi setelah disetujui manusia lewat CLI approve.", json!({
            "type":"object","additionalProperties":false,
            "properties":{
                "judul":{"type":"string","minLength":1,"maxLength":120},
                "tanggal":{"type":"string","description":"YYYY-MM-DD"},
                "jam_mulai":{"type":"integer","minimum":0,"maximum":23},
                "durasi_jam":{"type":"integer","minimum":1,"maximum":24},
                "divisi":{"type":"string","maxLength":60},
                "anggota_ids":{"type":"array","items":{"type":"string"},"maxItems":100}
            },
            "required":["judul","tanggal","jam_mulai","durasi_jam"]
        })),
        tool("ubah_jadwal", "Usulkan perubahan jadwal (draft Usulan AI). Hanya Ketua/Koordinator; resmi setelah disetujui manusia.", json!({
            "type":"object","additionalProperties":false,
            "properties":{
                "id":{"type":"string"},
                "judul":{"type":"string","minLength":1,"maxLength":120},
                "tanggal":{"type":"string"},
                "jam_mulai":{"type":"integer","minimum":0,"maximum":23},
                "durasi_jam":{"type":"integer","minimum":1,"maximum":24},
                "divisi":{"type":"string","maxLength":60}
            },
            "required":["id"]
        })),
        tool("buat_tugas", "Usulkan tugas untuk anggota (draft Usulan AI). Hanya Ketua/Koordinator; resmi setelah disetujui manusia.", json!({
            "type":"object","additionalProperties":false,
            "properties":{
                "judul":{"type":"string","minLength":1,"maxLength":160},
                "penanggung_jawab_id":{"type":"string"},
                "tenggat":{"type":"string","description":"YYYY-MM-DD"},
                "prioritas":{"type":"string","enum":["rendah","sedang","tinggi"]},
                "divisi":{"type":"string","maxLength":60}
            },
            "required":["judul","penanggung_jawab_id","tenggat"]
        })),
        tool("bagi_tugas", "Usulkan pembagian banyak tugas secara seimbang berdasarkan beban dan divisi. Draft menunggu persetujuan manusia.", json!({
            "type":"object","additionalProperties":false,
            "properties":{
                "tugas":{"type":"array","minItems":1,"maxItems":100,"items":{
                    "type":"object","additionalProperties":false,
                    "properties":{
                        "judul":{"type":"string","minLength":1,"maxLength":160},
                        "tenggat":{"type":"string"},
                        "divisi":{"type":"string","maxLength":60},
                        "prioritas":{"type":"string","enum":["rendah","sedang","tinggi"]}
                    },
                    "required":["judul","tenggat"]
                }},
                "anggota_ids":{"type":"array","items":{"type":"string"},"maxItems":100}
            },
            "required":["tugas"]
        })),
        tool("buat_struktur_panitia", "Usulkan grup/panitia, anggota, dan pohon jabatan awal. Draft menunggu persetujuan Ketua/Koordinator manusia lewat CLI approve.", json!({
            "type":"object","additionalProperties":false,
            "properties":{
                "nama_panitia":{"type":"string","minLength":1,"maxLength":120},
                "nama_acara":{"type":"string","maxLength":120},
                "anggota":{"type":"array","minItems":1,"maxItems":200,"items":{
                    "type":"object","additionalProperties":false,
                    "properties":{
                        "id":{"type":"string","maxLength":80},
                        "nama":{"type":"string","minLength":1,"maxLength":100},
                        "jabatan":{"type":"string","enum":["ketua","wakil_ketua","sekretaris","bendahara","koordinator","anggota"]},
                        "divisi":{"type":"string","maxLength":60}
                    },
                    "required":["nama","jabatan"]
                }}
            },
            "required":["nama_panitia","anggota"]
        })),
        tool("cek_konflik_jadwal", "Periksa konflik jadwal pada tanggal dan jam tertentu.", json!({
            "type":"object","additionalProperties":false,
            "properties":{
                "tanggal":{"type":"string"},
                "jam_mulai":{"type":"integer","minimum":0,"maximum":23},
                "durasi_jam":{"type":"integer","minimum":1,"maximum":24},
                "anggota_id":{"type":"string"}
            },
            "required":["tanggal","jam_mulai","durasi_jam"]
        })),
        tool("ringkas_progres", "Ringkas kemajuan tugas dan jadwal grup.", json!({
            "type":"object","additionalProperties":false,"properties":{}
        })),
        tool("daftar_anggota", "Daftar anggota grup beserta nama profil dan status jabatan.", json!({
            "type":"object","additionalProperties":false,"properties":{}
        })),
        tool("hapus_data", "Usulkan penghapusan jadwal/tugas (AI dilarang di keuangan, termasuk transaksi). Tidak langsung dieksekusi; menunggu persetujuan manusia.", json!({
            "type":"object","additionalProperties":false,
            "properties":{
                "jenis":{"type":"string","enum":["jadwal","tugas"]},
                "id":{"type":"string"},
                "alasan":{"type":"string","maxLength":500}
            },
            "required":["jenis","id"]
        }))
    ])
}

fn tool(name: &str, description: &str, input_schema: Value) -> Value {
    json!({
        "name": name,
        "description": description,
        "inputSchema": input_schema
    })
}


/// Kata kunci keuangan yang dilarang keras untuk AI, dalam nama tool
/// maupun argumen. Keuangan hanya Bendahara/editor pilihan Bendahara
/// lewat aplikasi/CLI manusia; AI tidak membaca, menulis, atau
/// menyetujui keuangan dan tidak mengetahui password keuangan.
const FINANCE_KEYWORDS: &[&str] = &[
    "keuangan", "finance", "transaksi", "transaction", "anggaran",
    "budget", "pagu", "bendahara", "treasurer", "saldo", "balance",
    "pengeluaran", "pemasukan", "expense", "income", "kwitansi",
    "receipt", "lpj", "pengajuan_dana", "fund_request", "dana",
    "uang", "money", "payment", "pembayaran", "rekening", "invoice",
    "password_keuangan", "finance_password", "setujui_dana",
    "cairkan", "disburse",
];

fn contains_finance_keyword(text: &str) -> bool {
    let normalized = text.to_lowercase().replace('-', "_").replace(' ', "_");
    FINANCE_KEYWORDS
        .iter()
        .any(|keyword| normalized.contains(keyword))
}

fn arguments_touch_finance(value: &Value) -> bool {
    match value {
        Value::Object(map) => map.iter().any(|(key, item)| {
            // Nama jabatan (mis. "bendahara") pada struktur panitia
            // bukan akses keuangan; yang dilarang adalah data/aksi
            // keuangan.
            let structural = matches!(
                key.to_lowercase().as_str(),
                "jabatan" | "role" | "peran" | "status_jabatan"
            );
            contains_finance_keyword(key)
                || (!structural && arguments_touch_finance(item))
        }),
        Value::Array(items) => items.iter().any(arguments_touch_finance),
        Value::String(text) => {
            // Nilai string hanya diperiksa untuk istilah yang sangat
            // spesifik agar judul tugas biasa tidak ikut tertolak.
            let normalized = text.to_lowercase();
            [
                "transaksi", "keuangan", "saldo",
                "pengajuan dana", "password keuangan",
            ]
            .iter()
            .any(|keyword| normalized.contains(keyword))
        }
        _ => false,
    }
}

/// Tolak keras setiap panggilan AI yang menyentuh keuangan, termasuk
/// nama tool lama/variasi dan injeksi lewat argumen. Penolakan
/// dicatat di audit log oleh `call_tool`.
pub fn reject_finance_access(name: &str, args: &Value) -> Result<(), String> {
    if contains_finance_keyword(name) || arguments_touch_finance(args) {
        return Err(
            "DITOLAK: AI dilarang keras mengakses keuangan KalaArtha.              Tidak ada tool keuangan untuk AI; keuangan hanya              Bendahara/editor pilihan Bendahara dengan password dari              Ketua. Percobaan ini dicatat di audit log."
                .to_string(),
        );
    }
    Ok(())
}

pub fn call_tool(
    store: &Store,
    caller: &Caller,
    name: &str,
    arguments: &Value,
) -> Result<Value, String> {
    let mut data = store.load()?;
    let result = dispatch(store, &mut data, caller, name, arguments);
    match &result {
        Ok(value) => {
            store.save(&data)?;
            let status = value
                .get("status")
                .and_then(Value::as_str)
                .unwrap_or("berhasil");
            store.audit(
                &caller.id,
                caller.role.label(),
                name,
                status,
                "tool selesai",
            );
        }
        Err(error) => {
            store.audit(
                &caller.id,
                caller.role.label(),
                name,
                "ditolak",
                error,
            );
        }
    }
    result
}

fn dispatch(
    store: &Store,
    data: &mut StoreData,
    caller: &Caller,
    name: &str,
    args: &Value,
) -> Result<Value, String> {
    if !args.is_object() {
        return Err("Argumen tool harus berupa objek JSON.".to_string());
    }
    reject_finance_access(name, args)?;
    match name {
        "buat_struktur_panitia" => create_structure(data, caller, args),
        "buat_jadwal" => {
            require_member_role(data, caller, true)?;
            create_schedule(data, caller, args)
        }
        "ubah_jadwal" => {
            require_member_role(data, caller, true)?;
            update_schedule(data, caller, args)
        }
        "buat_tugas" => {
            require_member_role(data, caller, true)?;
            create_task(data, caller, args)
        }
        "bagi_tugas" => {
            require_member_role(data, caller, true)?;
            distribute_tasks(data, caller, args)
        }
        "cek_konflik_jadwal" => {
            require_member(data, caller)?;
            check_conflicts(data, args)
        }
        "ringkas_progres" => {
            require_member(data, caller)?;
            Ok(progress_summary(data))
        }
        "daftar_anggota" => {
            require_member(data, caller)?;
            Ok(json!({
                "grup": data.committee_name,
                "jumlah": data.members.len(),
                "anggota": data.members.iter().map(|member| json!({
                    "id": member.id,
                    "nama_profil": member.name,
                    "status_jabatan": member.role.label(),
                    "divisi": member.division
                })).collect::<Vec<_>>()
            }))
        }
        "hapus_data" => {
            require_member(data, caller)?;
            propose_delete(store, data, caller, args)
        }
        _ => Err(format!("Tool tidak dikenal: {name}")),
    }
}

fn require_member(data: &StoreData, caller: &Caller) -> Result<(), String> {
    if data.members.is_empty() {
        return Err("Grup belum dibuat. Gunakan buat_struktur_panitia dulu.".to_string());
    }
    let member = data
        .member(&caller.id)
        .ok_or_else(|| "Pemanggil bukan anggota grup.".to_string())?;
    if member.role != caller.role {
        return Err("Jabatan pemanggil tidak cocok dengan data anggota grup.".to_string());
    }
    Ok(())
}

fn require_member_role(
    data: &StoreData,
    caller: &Caller,
    schedule_manager: bool,
) -> Result<(), String> {
    require_member(data, caller)?;
    if schedule_manager && !caller.role.can_edit_schedule() {
        return Err("Hanya Ketua atau Koordinator yang boleh mengatur jadwal/tugas.".to_string());
    }
    Ok(())
}

fn text(args: &Value, key: &str, max: usize) -> Result<String, String> {
    let value = args
        .get(key)
        .and_then(Value::as_str)
        .ok_or_else(|| format!("{key} wajib berupa teks."))?
        .trim()
        .to_string();
    if value.is_empty() || value.chars().count() > max {
        return Err(format!("{key} harus 1-{max} karakter."));
    }
    Ok(value)
}

fn optional_text(args: &Value, key: &str, max: usize) -> Result<String, String> {
    match args.get(key) {
        None | Some(Value::Null) => Ok(String::new()),
        Some(value) => {
            let text = value
                .as_str()
                .ok_or_else(|| format!("{key} harus berupa teks."))?
                .trim()
                .to_string();
            if text.chars().count() > max {
                return Err(format!("{key} maksimal {max} karakter."));
            }
            Ok(text)
        }
    }
}

fn integer(args: &Value, key: &str, min: i64, max: i64) -> Result<i64, String> {
    let value = args
        .get(key)
        .and_then(Value::as_i64)
        .ok_or_else(|| format!("{key} wajib berupa angka bulat."))?;
    if value < min || value > max {
        return Err(format!("{key} harus antara {min} dan {max}."));
    }
    Ok(value)
}


pub fn validate_date(value: &str) -> Result<(i32, u32, u32), String> {
    let parts: Vec<&str> = value.split('-').collect();
    if parts.len() != 3 || parts[0].len() != 4 || parts[1].len() != 2 || parts[2].len() != 2 {
        return Err("Tanggal harus berformat YYYY-MM-DD.".to_string());
    }
    let year: i32 = parts[0]
        .parse()
        .map_err(|_| "Tahun tanggal tidak valid.".to_string())?;
    let month: u32 = parts[1]
        .parse()
        .map_err(|_| "Bulan tanggal tidak valid.".to_string())?;
    let day: u32 = parts[2]
        .parse()
        .map_err(|_| "Hari tanggal tidak valid.".to_string())?;
    if !(2020..=2100).contains(&year) || !(1..=12).contains(&month) {
        return Err("Tanggal di luar rentang yang diizinkan.".to_string());
    }
    let leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;
    let max_day = match month {
        2 if leap => 29,
        2 => 28,
        4 | 6 | 9 | 11 => 30,
        _ => 31,
    };
    if day == 0 || day > max_day {
        return Err("Tanggal tidak valid pada bulan tersebut.".to_string());
    }
    Ok((year, month, day))
}


fn slug(value: &str) -> String {
    let mut result = String::new();
    for ch in value.to_lowercase().chars() {
        if ch.is_alphanumeric() {
            result.push(ch);
        } else if !result.ends_with('-') && !result.is_empty() {
            result.push('-');
        }
    }
    result.trim_matches('-').chars().take(60).collect()
}

fn create_structure(
    data: &mut StoreData,
    caller: &Caller,
    args: &Value,
) -> Result<Value, String> {
    if !data.members.is_empty() && caller.role != Role::Ketua {
        return Err("Hanya Ketua yang dapat membuat ulang struktur grup yang sudah ada.".to_string());
    }
    let committee_name = text(args, "nama_panitia", 120)?;
    let event_name = optional_text(args, "nama_acara", 120)?;
    let raw_members = args
        .get("anggota")
        .and_then(Value::as_array)
        .ok_or_else(|| "anggota wajib berupa array.".to_string())?;
    if raw_members.is_empty() || raw_members.len() > 200 {
        return Err("Jumlah anggota harus 1-200.".to_string());
    }

    let mut members = Vec::new();
    let mut used_ids = std::collections::HashSet::new();
    let mut chair_count = 0;
    let mut treasurer_count = 0;
    for raw in raw_members {
        let name = text(raw, "nama", 100)?;
        let role_text = text(raw, "jabatan", 30)?;
        let role = Role::parse(&role_text)
            .ok_or_else(|| format!("Jabatan tidak dikenal: {role_text}"))?;
        if role == Role::Ketua {
            chair_count += 1;
        }
        if role == Role::Bendahara {
            treasurer_count += 1;
        }
        let requested_id = optional_text(raw, "id", 80)?;
        let mut id = if requested_id.is_empty() {
            slug(&name)
        } else {
            slug(&requested_id)
        };
        if id.is_empty() {
            return Err("ID anggota tidak valid.".to_string());
        }
        let base = id.clone();
        let mut suffix = 2;
        while !used_ids.insert(id.clone()) {
            id = format!("{base}-{suffix}");
            suffix += 1;
        }
        members.push(Member {
            id,
            name,
            role,
            division: optional_text(raw, "divisi", 60)?,
            finance_editor: false,
        });
    }
    if chair_count != 1 {
        return Err("Struktur harus mempunyai tepat satu Ketua.".to_string());
    }
    if treasurer_count > 1 {
        return Err("Struktur hanya boleh mempunyai satu Bendahara utama.".to_string());
    }
    if !members.iter().any(|member| member.id == caller.id) {
        return Err("Pemanggil harus termasuk anggota struktur yang dibuat.".to_string());
    }

    let chair_id = members
        .iter()
        .find(|member| member.role == Role::Ketua)
        .map(|member| member.id.clone());
    let wakil_id = members
        .iter()
        .find(|member| member.role == Role::WakilKetua)
        .map(|member| member.id.clone());
    let mut positions = Vec::new();
    for member in &members {
        let title = if member.division.is_empty() {
            member.role.label().to_string()
        } else if member.role == Role::Koordinator {
            format!("Koordinator {}", member.division)
        } else if member.role == Role::Anggota {
            format!("Anggota {}", member.division)
        } else {
            member.role.label().to_string()
        };
        let parent_id = match member.role {
            Role::Ketua => None,
            Role::Koordinator | Role::Anggota => {
                wakil_id.clone().or_else(|| chair_id.clone())
            }
            _ => chair_id.clone(),
        };
        positions.push(Position {
            id: format!("jabatan-{}", member.id),
            title,
            role: member.role.clone(),
            division: member.division.clone(),
            member_id: Some(member.id.clone()),
            parent_id: parent_id.map(|id| format!("jabatan-{id}")),
        });
    }

    let has_treasurer = members.iter().any(|m| m.role == Role::Bendahara);
    let payload = json!({
        "nama_panitia": committee_name,
        "nama_acara": event_name,
        "anggota": serde_json::to_value(&members).unwrap_or(Value::Null),
        "jabatan": serde_json::to_value(&positions).unwrap_or(Value::Null),
        "ada_bendahara": has_treasurer
    });
    let title = format!("Struktur panitia {}", payload["nama_panitia"].as_str().unwrap_or(""));
    let mut result = add_proposal(data, caller, "struktur_panitia", title, payload);
    result["catatan"] = json!(if has_treasurer {
        "Draft struktur menunggu persetujuan Ketua/Koordinator manusia lewat CLI approve. Setelah resmi, Ketua dan Bendahara membuat password keuangan lewat setup-password."
    } else {
        "Draft struktur menunggu persetujuan manusia. Ketua perlu menunjuk Bendahara sebelum password keuangan dibuat."
    });
    Ok(result)
}

fn schedule_conflicts(
    data: &StoreData,
    date: &str,
    start: u32,
    duration: u32,
    member_id: Option<&str>,
    exclude_id: Option<&str>,
) -> Vec<Value> {
    let end = start + duration;
    data.schedules
        .iter()
        .filter(|schedule| {
            schedule.date == date
                && Some(schedule.id.as_str()) != exclude_id
                && start < schedule.start_hour + schedule.duration_hours
                && schedule.start_hour < end
                && member_id
                    .map(|id| {
                        schedule.member_ids.is_empty()
                            || schedule.member_ids.iter().any(|item| item == id)
                    })
                    .unwrap_or(true)
        })
        .map(|schedule| {
            json!({
                "id": schedule.id,
                "judul": schedule.title,
                "tanggal": schedule.date,
                "jam_mulai": schedule.start_hour,
                "durasi_jam": schedule.duration_hours
            })
        })
        .collect()
}

fn create_schedule(data: &mut StoreData, caller: &Caller, args: &Value) -> Result<Value, String> {
    let title = text(args, "judul", 120)?;
    let date = text(args, "tanggal", 10)?;
    validate_date(&date)?;
    let start = integer(args, "jam_mulai", 0, 23)? as u32;
    let duration = integer(args, "durasi_jam", 1, 24)? as u32;
    if start + duration > 24 {
        return Err("Jadwal tidak boleh melewati tengah malam.".to_string());
    }
    let member_ids = match args.get("anggota_ids") {
        None => Vec::new(),
        Some(Value::Array(items)) => {
            if items.len() > 100 {
                return Err("anggota_ids maksimal 100.".to_string());
            }
            let mut ids = Vec::new();
            for item in items {
                let id = item
                    .as_str()
                    .ok_or_else(|| "anggota_ids harus berisi teks.".to_string())?;
                if data.member(id).is_none() {
                    return Err(format!("Anggota tidak ditemukan: {id}"));
                }
                ids.push(id.to_string());
            }
            ids
        }
        _ => return Err("anggota_ids harus berupa array.".to_string()),
    };
    let conflicts = schedule_conflicts(data, &date, start, duration, None, None);
    if !conflicts.is_empty() {
        return Err(format!(
            "Jadwal bentrok dengan {} jadwal lain. Gunakan cek_konflik_jadwal.",
            conflicts.len()
        ));
    }
    let schedule = Schedule {
        id: data.next_id("jadwal"),
        title,
        date,
        start_hour: start,
        duration_hours: duration,
        division: optional_text(args, "divisi", 60)?,
        member_ids,
    };
    let title = schedule.title.clone();
    let payload = serde_json::to_value(&schedule).unwrap_or(Value::Null);
    let result = add_proposal(data, caller, "jadwal", title, payload);
    Ok(result)
}

fn update_schedule(data: &mut StoreData, caller: &Caller, args: &Value) -> Result<Value, String> {
    let id = text(args, "id", 80)?;
    let index = data
        .schedules
        .iter()
        .position(|schedule| schedule.id == id)
        .ok_or_else(|| "Jadwal tidak ditemukan.".to_string())?;
    let mut updated = data.schedules[index].clone();
    if args.get("judul").is_some() {
        updated.title = text(args, "judul", 120)?;
    }
    if args.get("tanggal").is_some() {
        updated.date = text(args, "tanggal", 10)?;
        validate_date(&updated.date)?;
    }
    if args.get("jam_mulai").is_some() {
        updated.start_hour = integer(args, "jam_mulai", 0, 23)? as u32;
    }
    if args.get("durasi_jam").is_some() {
        updated.duration_hours = integer(args, "durasi_jam", 1, 24)? as u32;
    }
    if args.get("divisi").is_some() {
        updated.division = optional_text(args, "divisi", 60)?;
    }
    if updated.start_hour + updated.duration_hours > 24 {
        return Err("Jadwal tidak boleh melewati tengah malam.".to_string());
    }
    let conflicts = schedule_conflicts(
        data,
        &updated.date,
        updated.start_hour,
        updated.duration_hours,
        None,
        Some(&id),
    );
    if !conflicts.is_empty() {
        return Err("Perubahan jadwal bentrok dengan jadwal lain.".to_string());
    }
    let title = format!("Ubah jadwal {}", updated.title);
    let payload = serde_json::to_value(&updated).unwrap_or(Value::Null);
    Ok(add_proposal(data, caller, "ubah_jadwal", title, payload))
}

fn create_task(data: &mut StoreData, caller: &Caller, args: &Value) -> Result<Value, String> {
    let title = text(args, "judul", 160)?;
    let assignee = text(args, "penanggung_jawab_id", 80)?;
    if data.member(&assignee).is_none() {
        return Err("Penanggung jawab bukan anggota grup.".to_string());
    }
    let due = text(args, "tenggat", 10)?;
    validate_date(&due)?;
    let priority = optional_text(args, "prioritas", 20)?;
    let priority = if priority.is_empty() {
        "sedang".to_string()
    } else if ["rendah", "sedang", "tinggi"].contains(&priority.as_str()) {
        priority
    } else {
        return Err("Prioritas harus rendah, sedang, atau tinggi.".to_string());
    };
    let task = Task {
        id: data.next_id("tugas"),
        title,
        assignee_id: assignee,
        due_date: due,
        priority,
        status: "belum_mulai".to_string(),
        division: optional_text(args, "divisi", 60)?,
    };
    let title = task.title.clone();
    let payload = serde_json::to_value(&task).unwrap_or(Value::Null);
    Ok(add_proposal(data, caller, "tugas", title, payload))
}

fn distribute_tasks(data: &mut StoreData, caller: &Caller, args: &Value) -> Result<Value, String> {
    let raw_tasks = args
        .get("tugas")
        .and_then(Value::as_array)
        .ok_or_else(|| "tugas wajib berupa array.".to_string())?;
    if raw_tasks.is_empty() || raw_tasks.len() > 100 {
        return Err("Jumlah tugas harus 1-100.".to_string());
    }
    let candidate_ids: Vec<String> = match args.get("anggota_ids") {
        None => data.members.iter().map(|member| member.id.clone()).collect(),
        Some(Value::Array(items)) => {
            let mut ids = Vec::new();
            for item in items {
                let id = item
                    .as_str()
                    .ok_or_else(|| "anggota_ids harus berisi teks.".to_string())?;
                if data.member(id).is_none() {
                    return Err(format!("Anggota tidak ditemukan: {id}"));
                }
                ids.push(id.to_string());
            }
            ids
        }
        _ => return Err("anggota_ids harus berupa array.".to_string()),
    };
    if candidate_ids.is_empty() {
        return Err("Tidak ada anggota penerima tugas.".to_string());
    }

    let mut load: HashMap<String, usize> = candidate_ids
        .iter()
        .map(|id| {
            (
                id.clone(),
                data.tasks
                    .iter()
                    .filter(|task| &task.assignee_id == id && task.status != "selesai")
                    .count(),
            )
        })
        .collect();
    let mut assignments = Vec::new();
    let mut draft_tasks: Vec<Task> = Vec::new();

    for raw in raw_tasks {
        let title = text(raw, "judul", 160)?;
        let due = text(raw, "tenggat", 10)?;
        validate_date(&due)?;
        let division = optional_text(raw, "divisi", 60)?;
        let priority = optional_text(raw, "prioritas", 20)?;
        let priority = if priority.is_empty() {
            "sedang".to_string()
        } else if ["rendah", "sedang", "tinggi"].contains(&priority.as_str()) {
            priority
        } else {
            return Err("Prioritas harus rendah, sedang, atau tinggi.".to_string());
        };

        // Skor: beban tugas terbuka dikurangi kecocokan divisi. Beban
        // tetap faktor utama agar pembagian seimbang.
        let assignee = candidate_ids
            .iter()
            .min_by_key(|id| {
                let member = data.member(id).expect("candidate validated");
                let division_bonus = if !division.is_empty()
                    && member.division.eq_ignore_ascii_case(&division)
                {
                    1usize
                } else {
                    0usize
                };
                load.get(*id).copied().unwrap_or(0) as i64 * 2 - division_bonus as i64
            })
            .expect("candidate not empty")
            .clone();
        *load.entry(assignee.clone()).or_insert(0) += 1;
        let task = Task {
            id: data.next_id("tugas"),
            title,
            assignee_id: assignee.clone(),
            due_date: due,
            priority,
            status: "belum_mulai".to_string(),
            division,
        };
        assignments.push(json!({
            "draft_tugas_id": task.id,
            "judul": task.title,
            "penanggung_jawab_id": assignee,
            "penanggung_jawab": data.member(&assignee).map(|m| m.name.clone()),
            "beban_tugas_terbuka": load.get(&assignee).copied().unwrap_or(0)
        }));
        draft_tasks.push(task);
    }
    let payload = json!({
        "tugas": serde_json::to_value(&draft_tasks).unwrap_or(Value::Null),
        "pembagian": assignments,
        "beban": load
    });
    let mut result = add_proposal(
        data,
        caller,
        "bagi_tugas",
        format!("Pembagian {} tugas", draft_tasks.len()),
        payload,
    );
    result["pembagian"] = result["payload"]["pembagian"].clone();
    result["beban"] = result["payload"]["beban"].clone();
    Ok(result)
}

fn check_conflicts(data: &StoreData, args: &Value) -> Result<Value, String> {
    let date = text(args, "tanggal", 10)?;
    validate_date(&date)?;
    let start = integer(args, "jam_mulai", 0, 23)? as u32;
    let duration = integer(args, "durasi_jam", 1, 24)? as u32;
    if start + duration > 24 {
        return Err("Jadwal tidak boleh melewati tengah malam.".to_string());
    }
    let member_id = optional_text(args, "anggota_id", 80)?;
    if !member_id.is_empty() && data.member(&member_id).is_none() {
        return Err("Anggota tidak ditemukan.".to_string());
    }
    let conflicts = schedule_conflicts(
        data,
        &date,
        start,
        duration,
        if member_id.is_empty() {
            None
        } else {
            Some(member_id.as_str())
        },
        None,
    );
    Ok(json!({
        "status":"berhasil",
        "ada_konflik": !conflicts.is_empty(),
        "konflik": conflicts
    }))
}

fn progress_summary(data: &StoreData) -> Value {
    let done = data.tasks.iter().filter(|task| task.status == "selesai").count();
    let doing = data
        .tasks
        .iter()
        .filter(|task| task.status == "sedang_dikerjakan")
        .count();
    json!({
        "status":"berhasil",
        "grup": data.committee_name,
        "anggota": data.members.len(),
        "jadwal": data.schedules.len(),
        "tugas_total": data.tasks.len(),
        "tugas_selesai": done,
        "tugas_dikerjakan": doing,
        "tugas_belum_mulai": data.tasks.len().saturating_sub(done + doing),
        "persen_selesai": if data.tasks.is_empty() { 0 } else { done * 100 / data.tasks.len() }
    })
}

fn add_proposal(
    data: &mut StoreData,
    caller: &Caller,
    kind: &str,
    title: String,
    payload: Value,
) -> Value {
    let proposal = Proposal {
        id: data.next_id("usulan"),
        kind: kind.to_string(),
        title,
        payload,
        requested_by: caller.id.clone(),
        status: ProposalStatus::MenungguPersetujuan,
        created_at_unix: now_unix(),
        decided_by: None,
    };
    let result = json!({
        "status":"menunggu_persetujuan_manusia",
        "usulan_id": proposal.id,
        "jenis": proposal.kind,
        "judul": proposal.title,
        "payload": proposal.payload,
        "catatan":"Usulan AI belum menjadi data resmi. Manusia berwenang menyetujui lewat perintah approve di terminal; AI tidak dapat menyetujui sendiri."
    });
    data.proposals.push(proposal);
    result
}

fn propose_delete(
    store: &Store,
    data: &mut StoreData,
    caller: &Caller,
    args: &Value,
) -> Result<Value, String> {
    let _ = store;
    let kind = text(args, "jenis", 20)?;
    let id = text(args, "id", 80)?;
    // AI dilarang di keuangan, termasuk menghapus transaksi.
    let exists = match kind.as_str() {
        "jadwal" => data.schedules.iter().any(|item| item.id == id),
        "tugas" => data.tasks.iter().any(|item| item.id == id),
        "transaksi" => {
            return Err(
                "AI dilarang mengakses keuangan, termasuk menghapus transaksi. Keuangan murni diatur Bendahara."
                    .to_string(),
            )
        }
        _ => return Err("Jenis hapus harus jadwal atau tugas.".to_string()),
    };
    if !exists {
        return Err("Data yang akan dihapus tidak ditemukan.".to_string());
    }
    if !caller.role.can_edit_schedule() {
        return Err("Hanya Ketua/Koordinator yang dapat mengusulkan hapus jadwal/tugas.".to_string());
    }
    Ok(add_proposal(
        data,
        caller,
        "hapus_data",
        format!("Hapus {kind} {id}"),
        json!({
            "jenis":kind,
            "id":id,
            "alasan":optional_text(args, "alasan", 500)?
        }),
    ))
}

/// Persetujuan manusia dari CLI terminal, bukan tool MCP. Dengan begitu
/// AI tidak dapat menyetujui usulannya sendiri.
pub fn decide_proposal(
    store: &Store,
    proposal_id: &str,
    approver_id: &str,
    approve: bool,
) -> Result<Value, String> {
    let mut data = store.load()?;
    let index = data
        .proposals
        .iter()
        .position(|proposal| proposal.id == proposal_id)
        .ok_or_else(|| "Usulan tidak ditemukan.".to_string())?;
    if data.proposals[index].status != ProposalStatus::MenungguPersetujuan {
        return Err("Usulan sudah diputuskan.".to_string());
    }
    let proposal = data.proposals[index].clone();
    let approver = match data.member(approver_id).cloned() {
        Some(member) => member,
        None if proposal.kind == "struktur_panitia" => {
            // Bootstrap: grup belum resmi, penyetuju adalah Ketua/
            // Koordinator di dalam draft struktur itu sendiri.
            let members: Vec<Member> = serde_json::from_value(
                proposal.payload.get("anggota").cloned().unwrap_or(Value::Null),
            )
            .map_err(|_| "Draft struktur tidak valid.".to_string())?;
            members
                .into_iter()
                .find(|member| member.id == approver_id)
                .ok_or_else(|| "Penyetuju bukan anggota draft struktur.".to_string())?
        }
        None => return Err("Penyetuju bukan anggota grup.".to_string()),
    };
    if !approver.role.can_edit_schedule() {
        return Err("Hanya Ketua/Koordinator yang menyetujui usulan ini. Anggota biasa tidak dapat menyetujui.".to_string());
    }

    if approve {
        apply_proposal(&mut data, &proposal)?;
    }
    data.proposals[index].status = if approve {
        ProposalStatus::Disetujui
    } else {
        ProposalStatus::Ditolak
    };
    data.proposals[index].decided_by = Some(approver.id.clone());
    store.save(&data)?;
    store.audit(
        &approver.id,
        approver.role.label(),
        "persetujuan_manusia",
        if approve { "disetujui" } else { "ditolak" },
        proposal_id,
    );
    Ok(json!({
        "status": if approve { "disetujui" } else { "ditolak" },
        "usulan_id": proposal_id,
        "disetujui_oleh": approver.name
    }))
}

fn apply_proposal(data: &mut StoreData, proposal: &Proposal) -> Result<(), String> {
    match proposal.kind.as_str() {
        "jadwal" => {
            let schedule: Schedule = serde_json::from_value(proposal.payload.clone())
                .map_err(|_| "Draft jadwal tidak valid.".to_string())?;
            validate_date(&schedule.date)?;
            if !schedule_conflicts(
                data,
                &schedule.date,
                schedule.start_hour,
                schedule.duration_hours,
                None,
                None,
            )
            .is_empty()
            {
                return Err("Jadwal usulan kini bentrok dengan jadwal resmi.".to_string());
            }
            data.schedules.push(schedule);
            Ok(())
        }
        "ubah_jadwal" => {
            let updated: Schedule = serde_json::from_value(proposal.payload.clone())
                .map_err(|_| "Draft perubahan jadwal tidak valid.".to_string())?;
            validate_date(&updated.date)?;
            let index = data
                .schedules
                .iter()
                .position(|schedule| schedule.id == updated.id)
                .ok_or_else(|| "Jadwal yang diubah tidak ditemukan.".to_string())?;
            data.schedules[index] = updated;
            Ok(())
        }
        "tugas" => {
            let task: Task = serde_json::from_value(proposal.payload.clone())
                .map_err(|_| "Draft tugas tidak valid.".to_string())?;
            validate_date(&task.due_date)?;
            if data.member(&task.assignee_id).is_none() {
                return Err("Penanggung jawab draft bukan anggota grup.".to_string());
            }
            data.tasks.push(task);
            Ok(())
        }
        "bagi_tugas" => {
            let tasks: Vec<Task> = serde_json::from_value(
                proposal.payload.get("tugas").cloned().unwrap_or(Value::Null),
            )
            .map_err(|_| "Draft pembagian tugas tidak valid.".to_string())?;
            for task in &tasks {
                validate_date(&task.due_date)?;
                if data.member(&task.assignee_id).is_none() {
                    return Err("Penanggung jawab draft bukan anggota grup.".to_string());
                }
            }
            data.tasks.extend(tasks);
            Ok(())
        }
        "struktur_panitia" => {
            data.committee_name = text(&proposal.payload, "nama_panitia", 120)?;
            data.event_name = optional_text(&proposal.payload, "nama_acara", 120)?;
            data.members = serde_json::from_value(
                proposal.payload.get("anggota").cloned().unwrap_or(Value::Null),
            )
            .map_err(|_| "Draft anggota struktur tidak valid.".to_string())?;
            data.positions = serde_json::from_value(
                proposal.payload.get("jabatan").cloned().unwrap_or(Value::Null),
            )
            .map_err(|_| "Draft jabatan struktur tidak valid.".to_string())?;
            Ok(())
        }
        "hapus_data" => {
            let kind = text(&proposal.payload, "jenis", 20)?;
            let id = text(&proposal.payload, "id", 80)?;
            match kind.as_str() {
                "jadwal" => data.schedules.retain(|item| item.id != id),
                "tugas" => data.tasks.retain(|item| item.id != id),
                _ => return Err("Jenis hapus tidak dikenal.".to_string()),
            }
            Ok(())
        }
        _ => Err("Jenis usulan tidak dikenal.".to_string()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    fn test_store() -> (Store, std::path::PathBuf) {
        static COUNTER: std::sync::atomic::AtomicU64 =
            std::sync::atomic::AtomicU64::new(0);
        let unique = COUNTER.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
        let dir = std::env::temp_dir().join(format!(
            "kalaartha-mcp-tools-{}-{}-{}",
            std::process::id(),
            now_unix(),
            unique
        ));
        let _ = fs::remove_dir_all(&dir);
        (Store::new(dir.clone()), dir)
    }

    fn caller(id: &str, role: Role) -> Caller {
        Caller {
            id: id.to_string(),
            name: id.to_string(),
            role,
        }
    }

    fn seed(store: &Store) {
        let proposal = call_tool(
            store,
            &caller("alya", Role::Ketua),
            "buat_struktur_panitia",
            &json!({
                "nama_panitia":"Panitia Seminar",
                "nama_acara":"Seminar 2026",
                "anggota":[
                    {"id":"alya","nama":"Alya","jabatan":"ketua"},
                    {"id":"dimas","nama":"Dimas","jabatan":"bendahara"},
                    {"id":"eka","nama":"Eka","jabatan":"koordinator","divisi":"Acara"},
                    {"id":"gita","nama":"Gita","jabatan":"anggota","divisi":"Acara"},
                    {"id":"hadi","nama":"Hadi","jabatan":"anggota","divisi":"Perlengkapan"}
                ]
            }),
        )
        .unwrap();
        // Struktur hasil AI adalah draft: belum resmi sebelum
        // disetujui manusia (Ketua) lewat jalur persetujuan.
        assert_eq!(proposal["status"], "menunggu_persetujuan_manusia");
        assert!(store.load().unwrap().members.is_empty());
        let proposal_id = proposal["usulan_id"].as_str().unwrap();
        assert!(decide_proposal(store, proposal_id, "gita", true).is_err());
        decide_proposal(store, proposal_id, "alya", true).unwrap();
        assert_eq!(store.load().unwrap().members.len(), 5);
    }

    #[test]
    fn validasi_dan_penolakan_jabatan_salah() {
        let (store, dir) = test_store();
        seed(&store);
        let anggota = caller("gita", Role::Anggota);
        let denied = call_tool(
            &store,
            &anggota,
            "buat_jadwal",
            &json!({"judul":"Rapat","tanggal":"2026-12-22","jam_mulai":9,"durasi_jam":1}),
        );
        assert!(denied.is_err());

        let koordinator = caller("eka", Role::Koordinator);
        let invalid = call_tool(
            &store,
            &koordinator,
            "buat_jadwal",
            &json!({"judul":"Rapat","tanggal":"2026-02-30","jam_mulai":9,"durasi_jam":1}),
        );
        assert!(invalid.is_err());
        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn bagi_tugas_seimbang() {
        let (store, dir) = test_store();
        seed(&store);
        let result = call_tool(
            &store,
            &caller("eka", Role::Koordinator),
            "bagi_tugas",
            &json!({
                "anggota_ids":["gita","hadi"],
                "tugas":[
                    {"judul":"A","tenggat":"2026-12-25","divisi":"Acara"},
                    {"judul":"B","tenggat":"2026-12-25","divisi":"Perlengkapan"},
                    {"judul":"C","tenggat":"2026-12-25"},
                    {"judul":"D","tenggat":"2026-12-25"}
                ]
            }),
        )
        .unwrap();
        assert_eq!(result["status"], "menunggu_persetujuan_manusia");
        let load = result.get("beban").unwrap();
        assert_eq!(load["gita"], 2);
        assert_eq!(load["hadi"], 2);
        // Draft belum menjadi tugas resmi; anggota tidak bisa
        // menyetujui, Ketua menyetujui baru tugas resmi.
        assert!(store.load().unwrap().tasks.is_empty());
        let proposal_id = result["usulan_id"].as_str().unwrap();
        assert!(decide_proposal(&store, proposal_id, "gita", true).is_err());
        decide_proposal(&store, proposal_id, "alya", true).unwrap();
        assert_eq!(store.load().unwrap().tasks.len(), 4);
        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn ai_dilarang_di_keuangan() {
        let (store, dir) = test_store();
        seed(&store);
        let definitions = tool_definitions();
        let names: Vec<&str> = definitions
            .as_array()
            .unwrap()
            .iter()
            .filter_map(|tool| tool["name"].as_str())
            .collect();
        for forbidden in [
            "usulkan_anggaran",
            "catat_transaksi",
            "ringkas_keuangan",
            "deteksi_pengeluaran_dobel",
            "buat_draft_lpj",
        ] {
            assert!(!names.contains(&forbidden), "tool keuangan AI {forbidden} harus hilang");
            let denied = call_tool(
                &store,
                &caller("dimas", Role::Bendahara),
                forbidden,
                &json!({}),
            );
            assert!(denied.is_err(), "panggilan {forbidden} harus ditolak");
        }
        assert_eq!(names.len(), 9);
        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn variasi_tool_dan_injeksi_argumen_keuangan_ditolak_dan_tercatat() {
        let (store, dir) = test_store();
        seed(&store);
        // Variasi nama tool lama/baru, termasuk bahasa Inggris.
        for forbidden in [
            "lihat_saldo",
            "setujui_pengajuan_dana",
            "cairkan_dana",
            "finance_summary",
            "get-budget",
            "baca password keuangan",
            "export_lpj",
            "hapus_transaksi",
        ] {
            let denied = call_tool(
                &store,
                &caller("alya", Role::Ketua),
                forbidden,
                &json!({}),
            );
            let error = denied.expect_err("tool keuangan harus ditolak");
            assert!(error.contains("DITOLAK"), "{forbidden}: {error}");
        }
        // Injeksi keuangan lewat argumen tool yang sah.
        for args in [
            json!({"judul": "Rapat", "anggaran": 1000000}),
            json!({"judul": "Catat transaksi konsumsi"}),
            json!({"kind": "transaksi", "id": "t1"}),
            json!({"judul": "Rapat", "detail": {"saldo": 5000}}),
        ] {
            let denied = call_tool(
                &store,
                &caller("alya", Role::Ketua),
                "buat_tugas",
                &args,
            );
            assert!(denied.is_err(), "injeksi {args} harus ditolak");
        }
        // daftar_anggota tidak membocorkan akses keuangan.
        let members = call_tool(
            &store,
            &caller("alya", Role::Ketua),
            "daftar_anggota",
            &json!({}),
        )
        .unwrap();
        assert!(
            !members.to_string().contains("editor_keuangan"),
            "AI tidak boleh tahu siapa editor keuangan"
        );
        // Semua penolakan tercatat di audit log.
        let audit = fs::read_to_string(dir.join("audit.jsonl")).unwrap();
        assert!(audit.contains("lihat_saldo"));
        assert!(audit.contains("DITOLAK"));
        let _ = fs::remove_dir_all(dir);
    }
}
