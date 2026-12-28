use crate::model::{FinanceSession, StoreData};
use serde::Serialize;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

#[derive(Debug, Clone)]
pub struct Store {
    pub data_dir: PathBuf,
}

impl Store {
    pub fn from_env() -> Self {
        let data_dir = std::env::var("KALAARTHA_MCP_DATA_DIR")
            .map(PathBuf::from)
            .unwrap_or_else(|_| {
                let home = std::env::var("HOME").unwrap_or_else(|_| ".".to_string());
                Path::new(&home).join(".local/share/kalaartha-mcp")
            });
        Self { data_dir }
    }

    pub fn new(data_dir: PathBuf) -> Self {
        Self { data_dir }
    }

    fn data_path(&self) -> PathBuf {
        self.data_dir.join("data.json")
    }

    fn session_path(&self) -> PathBuf {
        self.data_dir.join("finance-session.json")
    }

    fn audit_path(&self) -> PathBuf {
        self.data_dir.join("audit.jsonl")
    }

    pub fn load(&self) -> Result<StoreData, String> {
        let path = self.data_path();
        if !path.exists() {
            return Ok(StoreData::default());
        }
        let text = fs::read_to_string(&path)
            .map_err(|error| format!("Data server tidak dapat dibaca: {error}"))?;
        serde_json::from_str(&text)
            .map_err(|error| format!("Data server rusak: {error}"))
    }

    pub fn save(&self, data: &StoreData) -> Result<(), String> {
        fs::create_dir_all(&self.data_dir)
            .map_err(|error| format!("Folder data tidak dapat dibuat: {error}"))?;
        let text = serde_json::to_string_pretty(data)
            .map_err(|error| format!("Data tidak dapat diserialisasi: {error}"))?;
        let temporary = self.data_dir.join("data.json.tmp");
        fs::write(&temporary, text)
            .map_err(|error| format!("Data tidak dapat ditulis: {error}"))?;
        fs::rename(&temporary, self.data_path())
            .map_err(|error| format!("Data tidak dapat disimpan: {error}"))
    }

    pub fn load_session(&self) -> Option<FinanceSession> {
        let text = fs::read_to_string(self.session_path()).ok()?;
        serde_json::from_str(&text).ok()
    }

    pub fn save_session(&self, session: &FinanceSession) -> Result<(), String> {
        fs::create_dir_all(&self.data_dir)
            .map_err(|error| format!("Folder data tidak dapat dibuat: {error}"))?;
        let text = serde_json::to_string_pretty(session)
            .map_err(|error| format!("Sesi tidak dapat diserialisasi: {error}"))?;
        fs::write(self.session_path(), text)
            .map_err(|error| format!("Sesi tidak dapat disimpan: {error}"))
    }

    pub fn clear_session(&self) {
        let _ = fs::remove_file(self.session_path());
    }

    pub fn audit(
        &self,
        caller_id: &str,
        caller_role: &str,
        tool: &str,
        result: &str,
        detail: &str,
    ) {
        #[derive(Serialize)]
        struct AuditEntry<'a> {
            at_unix: i64,
            caller_id: &'a str,
            caller_role: &'a str,
            tool: &'a str,
            result: &'a str,
            detail: &'a str,
        }

        if fs::create_dir_all(&self.data_dir).is_err() {
            return;
        }
        let entry = AuditEntry {
            at_unix: now_unix(),
            caller_id,
            caller_role,
            tool,
            result,
            detail,
        };
        if let Ok(line) = serde_json::to_string(&entry) {
            if let Ok(mut file) = fs::OpenOptions::new()
                .create(true)
                .append(true)
                .open(self.audit_path())
            {
                let _ = writeln!(file, "{line}");
            }
        }
    }
}

pub fn now_unix() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|duration| duration.as_secs() as i64)
        .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{Member, Role};

    #[test]
    fn simpan_muat_dan_audit() {
        let dir = std::env::temp_dir().join(format!(
            "kalaartha-mcp-test-{}",
            std::process::id()
        ));
        let _ = fs::remove_dir_all(&dir);
        let store = Store::new(dir.clone());
        let mut data = StoreData::default();
        data.members.push(Member {
            id: "dimas".to_string(),
            name: "Dimas".to_string(),
            role: Role::Bendahara,
            division: String::new(),
            finance_editor: false,
        });
        store.save(&data).unwrap();
        let loaded = store.load().unwrap();
        assert_eq!(loaded.members[0].name, "Dimas");
        store.audit("dimas", "bendahara", "catat_transaksi", "usulan", "uji");
        let audit = fs::read_to_string(dir.join("audit.jsonl")).unwrap();
        assert!(audit.contains("catat_transaksi"));
        let _ = fs::remove_dir_all(dir);
    }
}
