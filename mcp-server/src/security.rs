use crate::model::{Caller, Role, StoreData};
use crate::store::{now_unix, Store};
use argon2::password_hash::{PasswordHash, PasswordHasher, PasswordVerifier, SaltString};
use rand_core::OsRng;
use argon2::Argon2;
use sha2::{Digest, Sha256};

/// Identitas pemanggil berasal dari konfigurasi MCP client yang dipasang
/// manusia di perangkatnya, bukan dari argumen tool yang dibuat AI.
///
/// Model kepercayaan:
/// - Server lokal stdio: file konfigurasi client di perangkat pengguna
///   adalah sumber identitas. AI tidak dapat mengubah env proses server.
/// - Server di-host: wajib token per pengguna. Bila
///   `KALAARTHA_MCP_TOKEN_HASH` (SHA-256 hex) diisi, token env
///   `KALAARTHA_MCP_TOKEN` harus cocok sebelum identitas diterima.
///   Token tidak pernah diterima lewat argumen tool.
pub fn caller_from_env() -> Result<Caller, String> {
    // Token MCP wajib: tanpa hash token server menolak jalan,
    // kecuali operator secara eksplisit memilih mode lokal tanpa
    // token (KALAARTHA_MCP_ALLOW_NO_TOKEN=1) untuk komputer sendiri.
    if std::env::var("KALAARTHA_MCP_TOKEN_HASH").is_err()
        && std::env::var("KALAARTHA_MCP_ALLOW_NO_TOKEN").as_deref() != Ok("1")
    {
        return Err(
            "KALAARTHA_MCP_TOKEN_HASH wajib diisi (SHA-256 hex token MCP).              Untuk pemakaian lokal di komputer sendiri tanpa token,              pasang KALAARTHA_MCP_ALLOW_NO_TOKEN=1 secara sadar."
                .to_string(),
        );
    }
    if let Ok(expected_hash) = std::env::var("KALAARTHA_MCP_TOKEN_HASH") {
        let token = std::env::var("KALAARTHA_MCP_TOKEN")
            .map_err(|_| "Token MCP pengguna belum dipasang.".to_string())?;
        let actual_hash = format!("{:x}", Sha256::digest(token.as_bytes()));
        if !constant_time_eq(actual_hash.as_bytes(), expected_hash.trim().as_bytes()) {
            return Err("Token MCP pengguna tidak valid.".to_string());
        }
    }
    let id = std::env::var("KALAARTHA_CALLER_ID")
        .map_err(|_| "KALAARTHA_CALLER_ID belum dipasang di konfigurasi MCP.".to_string())?;
    let name = std::env::var("KALAARTHA_CALLER_NAME").unwrap_or_else(|_| id.clone());
    let role_text = std::env::var("KALAARTHA_CALLER_ROLE")
        .map_err(|_| "KALAARTHA_CALLER_ROLE belum dipasang di konfigurasi MCP.".to_string())?;
    let role = Role::parse(&role_text)
        .ok_or_else(|| "KALAARTHA_CALLER_ROLE tidak dikenal.".to_string())?;
    if id.trim().is_empty() || id.len() > 80 {
        return Err("ID pemanggil MCP tidak valid.".to_string());
    }
    Ok(Caller {
        id: id.trim().to_string(),
        name: name.trim().to_string(),
        role,
    })
}

fn constant_time_eq(a: &[u8], b: &[u8]) -> bool {
    if a.len() != b.len() {
        return false;
    }
    let mut difference = 0u8;
    for i in 0..a.len() {
        difference |= a[i] ^ b[i];
    }
    difference == 0
}

pub fn validate_password_strength(password: &str) -> Result<(), String> {
    if password.chars().count() < 8 {
        return Err("Password keuangan minimal 8 karakter.".to_string());
    }
    if !password.chars().any(|c| c.is_alphabetic())
        || !password.chars().any(|c| c.is_ascii_digit())
    {
        return Err("Password keuangan harus memuat huruf dan angka.".to_string());
    }
    Ok(())
}

pub fn hash_password(password: &str) -> Result<String, String> {
    validate_password_strength(password)?;
    let salt = SaltString::generate(&mut OsRng);
    Argon2::default()
        .hash_password(password.as_bytes(), &salt)
        .map(|hash| hash.to_string())
        .map_err(|error| format!("Password tidak dapat di-hash: {error}"))
}

pub fn verify_password(password: &str, encoded_hash: &str) -> bool {
    let Ok(parsed) = PasswordHash::new(encoded_hash) else {
        return false;
    };
    Argon2::default()
        .verify_password(password.as_bytes(), &parsed)
        .is_ok()
}

/// Sesi keuangan hanya terbuka bila manusia Bendahara/editor sudah
/// menjalankan perintah unlock di terminal. AI tidak mempunyai tool
/// untuk memasukkan password.
pub fn finance_unlocked(store: &Store, data: &StoreData, caller: &Caller) -> bool {
    let Some(member) = data.member(&caller.id) else {
        return false;
    };
    if !member.has_finance_permission() || member.role != caller.role {
        return false;
    }
    let Some(session) = store.load_session() else {
        return false;
    };
    session.user_id == caller.id && session.expires_at_unix > now_unix()
}

pub fn require_finance_unlocked(
    store: &Store,
    data: &StoreData,
    caller: &Caller,
) -> Result<(), String> {
    let Some(member) = data.member(&caller.id) else {
        return Err("Pemanggil bukan anggota grup.".to_string());
    };
    if member.role != caller.role {
        return Err("Jabatan pemanggil tidak cocok dengan data anggota grup.".to_string());
    }
    if !member.has_finance_permission() {
        return Err(
            "Hanya Bendahara atau editor pilihan Bendahara yang boleh memakai tool keuangan."
                .to_string(),
        );
    }
    if data.finance_password_hash.is_none() {
        return Err(
            "Password keuangan belum dibuat Ketua dan Bendahara.".to_string(),
        );
    }
    if !finance_unlocked(store, data, caller) {
        return Err(
            "Keuangan terkunci. Manusia Bendahara/editor perlu menjalankan \
             perintah unlock di terminal; AI tidak boleh meminta password."
                .to_string(),
        );
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn argon2id_hash_tidak_memuat_plaintext() {
        let hash = hash_password("KalaArtha2026").unwrap();
        assert!(hash.starts_with("$argon2id$"));
        assert!(!hash.contains("KalaArtha2026"));
        assert!(verify_password("KalaArtha2026", &hash));
        assert!(!verify_password("Salah2026", &hash));
    }

    #[test]
    fn password_lemah_ditolak() {
        assert!(validate_password_strength("pendek1").is_err());
        assert!(validate_password_strength("hanyahuruf").is_err());
        assert!(validate_password_strength("Kala2026").is_ok());
    }
}
