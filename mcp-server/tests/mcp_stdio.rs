use kalaartha_mcp::store::{now_unix, Store};
use serde_json::{json, Value};
use std::io::Write;
use std::process::{Command, Stdio};

fn run_server(
    data_dir: &std::path::Path,
    caller_id: &str,
    caller_role: &str,
    requests: &[Value],
) -> Vec<Value> {
    let mut child = Command::new(env!("CARGO_BIN_EXE_kalaartha-mcp"))
        .arg("serve")
        .env("KALAARTHA_MCP_DATA_DIR", data_dir)
        .env("KALAARTHA_MCP_ALLOW_NO_TOKEN", "1")
        .env("KALAARTHA_CALLER_ID", caller_id)
        .env("KALAARTHA_CALLER_NAME", caller_id)
        .env("KALAARTHA_CALLER_ROLE", caller_role)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .expect("server MCP dapat dijalankan");
    {
        let stdin = child.stdin.as_mut().expect("stdin server");
        for request in requests {
            writeln!(stdin, "{request}").expect("kirim JSON-RPC");
        }
    }
    let output = child.wait_with_output().expect("server selesai");
    assert!(
        output.status.success(),
        "server gagal: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    String::from_utf8_lossy(&output.stdout)
        .lines()
        .map(|line| serde_json::from_str(line).expect("respons JSON valid"))
        .collect()
}

#[test]
fn stdio_initialize_tools_usulan_dan_ai_dilarang_keuangan() {
    let data_dir = std::env::temp_dir().join(format!(
        "kalaartha-mcp-stdio-{}-{}",
        std::process::id(),
        now_unix()
    ));
    let _ = std::fs::remove_dir_all(&data_dir);

    let ketua_responses = run_server(
        &data_dir,
        "alya",
        "ketua",
        &[
            json!({"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"uji","version":"1"}}}),
            json!({"jsonrpc":"2.0","method":"notifications/initialized"}),
            json!({"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}),
            json!({"jsonrpc":"2.0","id":3,"method":"tools/call","params":{
                "name":"buat_struktur_panitia",
                "arguments":{
                    "nama_panitia":"Panitia Seminar",
                    "nama_acara":"Seminar KalaArtha",
                    "anggota":[
                        {"id":"alya","nama":"Alya","jabatan":"ketua"},
                        {"id":"dimas","nama":"Dimas","jabatan":"bendahara"},
                        {"id":"eka","nama":"Eka","jabatan":"koordinator","divisi":"Acara"}
                    ]
                }
            }}),
        ],
    );
    assert_eq!(ketua_responses.len(), 3);
    assert_eq!(
        ketua_responses[0]["result"]["serverInfo"]["name"],
        "kalaartha-mcp"
    );
    let tools = ketua_responses[1]["result"]["tools"].as_array().unwrap();
    assert_eq!(tools.len(), 9);
    assert!(tools.iter().all(|tool| ![
        "usulkan_anggaran",
        "catat_transaksi",
        "ringkas_keuangan",
        "deteksi_pengeluaran_dobel",
        "buat_draft_lpj",
    ]
    .contains(&tool["name"].as_str().unwrap_or(""))));
    // Struktur hasil AI adalah draft menunggu persetujuan manusia.
    assert_eq!(
        ketua_responses[2]["result"]["structuredContent"]["status"],
        "menunggu_persetujuan_manusia"
    );
    let structure_proposal = ketua_responses[2]["result"]["structuredContent"]
        ["usulan_id"]
        .as_str()
        .unwrap()
        .to_string();
    let store = Store::new(data_dir.clone());
    assert!(store.load().unwrap().members.is_empty());
    let approve = Command::new(env!("CARGO_BIN_EXE_kalaartha-mcp"))
        .args([
            "approve",
            "--proposal",
            &structure_proposal,
            "--approver",
            "alya",
        ])
        .env("KALAARTHA_MCP_DATA_DIR", &data_dir)
        .output()
        .expect("CLI approve berjalan");
    assert!(
        approve.status.success(),
        "approve struktur gagal: {}",
        String::from_utf8_lossy(&approve.stderr)
    );
    assert_eq!(store.load().unwrap().members.len(), 3);

    // Jadwal hasil AI juga draft; resmi sesudah CLI approve.
    let jadwal_responses = run_server(
        &data_dir,
        "alya",
        "ketua",
        &[json!({"jsonrpc":"2.0","id":1,"method":"tools/call","params":{
            "name":"buat_jadwal",
            "arguments":{
                "judul":"Rapat perdana",
                "tanggal":"2026-12-22",
                "jam_mulai":9,
                "durasi_jam":2,
                "divisi":"Acara",
                "anggota_ids":["alya","dimas","eka"]
            }
        }})],
    );
    assert_eq!(
        jadwal_responses[0]["result"]["structuredContent"]["status"],
        "menunggu_persetujuan_manusia"
    );
    assert!(store.load().unwrap().schedules.is_empty());
    let jadwal_proposal = jadwal_responses[0]["result"]["structuredContent"]
        ["usulan_id"]
        .as_str()
        .unwrap()
        .to_string();
    let approve = Command::new(env!("CARGO_BIN_EXE_kalaartha-mcp"))
        .args(["approve", "--proposal", &jadwal_proposal, "--approver", "alya"])
        .env("KALAARTHA_MCP_DATA_DIR", &data_dir)
        .output()
        .expect("CLI approve jadwal berjalan");
    assert!(approve.status.success());
    assert_eq!(store.load().unwrap().schedules.len(), 1);

    // AI dilarang di keuangan: panggilan tool keuangan lama ditolak
    // walau pemanggilnya Bendahara.
    let bendahara_responses = run_server(
        &data_dir,
        "dimas",
        "bendahara",
        &[json!({"jsonrpc":"2.0","id":1,"method":"tools/call","params":{
            "name":"catat_transaksi",
            "arguments":{"judul":"Dana sponsor","nominal":5000000}
        }})],
    );
    assert_eq!(bendahara_responses[0]["result"]["isError"], true);
    assert!(store.load().unwrap().transactions.is_empty());
    let _ = std::fs::remove_dir_all(data_dir);
}
